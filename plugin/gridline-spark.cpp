#define WLR_USE_UNSTABLE

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <string>
#include <vector>

#include <src/Compositor.hpp>
#include <src/config/values/ConfigValues.hpp>
#include <src/desktop/state/FocusState.hpp>
#include <src/desktop/state/WindowState.hpp>
#if __has_include(<src/desktop/view/window/Window.hpp>)
#define GRIDLINE_HYPRLAND_057 1
#include <src/desktop/view/window/Window.hpp>
#include <src/desktop/view/window/WindowPresentation.hpp>
#include <src/render/Context.hpp>
#include <src/render/WindowRenderPresentation.hpp>
#else
#define GRIDLINE_HYPRLAND_057 0
#include <src/desktop/view/Window.hpp>
#endif
#include <src/event/EventBus.hpp>
#include <src/managers/SessionLockManager.hpp>
#include <src/managers/eventLoop/EventLoopManager.hpp>
#include <src/managers/eventLoop/EventLoopTimer.hpp>
#include <src/managers/fullscreen/FullscreenController.hpp>
#if __has_include(<src/output/Monitor.hpp>)
#include <src/output/Monitor.hpp>
#else
#include <src/helpers/Monitor.hpp>
#endif
#include <src/plugins/PluginAPI.hpp>
#include <src/render/Renderer.hpp>
#include <src/render/decorations/IHyprWindowDecoration.hpp>
#include <src/render/pass/RectPassElement.hpp>

namespace {

HANDLE PHANDLE    = nullptr;
bool   g_bRunning = false;

// Motion & Count
SP<Config::Values::CFloatValue> g_pLapSeconds;
SP<Config::Values::CIntValue>   g_pDirection;
SP<Config::Values::CIntValue>   g_pSparkCount;
SP<Config::Values::CIntValue>   g_pFps;

// Comet & Color
SP<Config::Values::CColorValue> g_pColor;
SP<Config::Values::CColorValue> g_pSecondaryColor;
SP<Config::Values::CColorValue> g_pHeadColor;
SP<Config::Values::CFloatValue> g_pOpacity;
SP<Config::Values::CFloatValue> g_pTailFraction;
SP<Config::Values::CFloatValue> g_pTailFalloff;
SP<Config::Values::CFloatValue> g_pHeadLength;
SP<Config::Values::CIntValue>   g_pSegments;

// Outer Glow / Bloom Halo
SP<Config::Values::CBoolValue>  g_pGlowEnabled;
SP<Config::Values::CFloatValue> g_pGlowRadius;
SP<Config::Values::CFloatValue> g_pGlowIntensity;
SP<Config::Values::CFloatValue> g_pGlowLength;
SP<Config::Values::CIntValue>   g_pGlowLayers;

// Window Behavior
SP<Config::Values::CBoolValue>  g_pActiveOnly;
SP<Config::Values::CFloatValue> g_pInactiveOpacity;
SP<Config::Values::CBoolValue>  g_pHideFullscreen;

SP<CEventLoopTimer> g_pAnimTimer;
CHyprSignalListener g_openWindowListener;
CHyprSignalListener g_configReloadListener;
CHyprSignalListener g_fullscreenListener;
CHyprSignalListener g_sessionUnlockListener;
PHLWINDOWREF        g_lastActiveWindow;
bool                g_lastActiveOnly = true;
bool                g_lastMuted      = false;

const auto g_startTime = std::chrono::steady_clock::now();

class CGridlineSparkDeco;
std::vector<CGridlineSparkDeco*> g_decos;

inline int winBorderSize(const PHLWINDOW& w) {
#if GRIDLINE_HYPRLAND_057
    return w->presentation().borderSize();
#else
    return w->getRealBorderSize();
#endif
}

inline double winRounding(const PHLWINDOW& w) {
#if GRIDLINE_HYPRLAND_057
    return static_cast<double>(w->presentation().rounding());
#else
    return static_cast<double>(w->rounding());
#endif
}

inline double winRoundingPower(const PHLWINDOW& w) {
#if GRIDLINE_HYPRLAND_057
    return static_cast<double>(w->presentation().roundingPower());
#else
    return static_cast<double>(w->roundingPower());
#endif
}

inline bool winIsVisible(const PHLWINDOW& w) {
    if (w->isHidden())
        return false;
#if GRIDLINE_HYPRLAND_057
    return w->presentation().renderPresentation().alphaVisible;
#else
    return w->visible();
#endif
}

inline bool isSessionLocked() {
    return g_pSessionLockManager && g_pSessionLockManager->isSessionLocked();
}

inline bool isDisplayOffOrInactive() {
    return !g_pCompositor || !g_pCompositor->m_dpmsStateOn || !g_pCompositor->m_sessionActive;
}

inline bool isWindowMonitorDpmsOn(const PHLWINDOW& w) {
    if (!w)
        return false;
    const auto mon = w->m_monitor.lock();
    return mon && mon->m_dpmsStatus;
}

struct SRGB {
    float r;
    float g;
    float b;
};

SRGB unpackColor(const SP<Config::Values::CColorValue>& val, uint64_t fallbackHex) {
    const uint64_t hex = val ? static_cast<uint64_t>(val->value()) : fallbackHex;
    return {
        static_cast<float>((hex >> 16) & 0xFF) / 255.0f,
        static_cast<float>((hex >> 8) & 0xFF) / 255.0f,
        static_cast<float>(hex & 0xFF) / 255.0f,
    };
}

bool isWindowTrueFullscreen(const PHLWINDOW& pWindow) {
    if (!pWindow)
        return false;
    const auto& fsCtrl = Fullscreen::controller();
    return fsCtrl && fsCtrl->isFullscreen(pWindow, Fullscreen::FSMODE_FULLSCREEN);
}

double currentDamagePad() {
    const bool   glowOn  = g_pGlowEnabled ? g_pGlowEnabled->value() : true;
    const double glowRad = g_pGlowRadius ? std::clamp(static_cast<double>(g_pGlowRadius->value()), 0.0, 24.0) : 10.0;
    return (glowOn ? glowRad : 0.0) + 2.0;
}

class CGridlineSparkDeco : public IHyprWindowDecoration {
  public:
    explicit CGridlineSparkDeco(PHLWINDOW pWindow) : IHyprWindowDecoration(pWindow), m_pWindow(pWindow) {
        g_decos.push_back(this);
    }

    ~CGridlineSparkDeco() override {
        std::erase(g_decos, this);
    }

    PHLWINDOW window() const {
        return m_pWindow.lock();
    }

    SDecorationPositioningInfo getPositioningInfo() override {
        SDecorationPositioningInfo info;
        info.policy         = DECORATION_POSITION_ABSOLUTE;
        info.edges          = DECORATION_EDGE_TOP | DECORATION_EDGE_BOTTOM | DECORATION_EDGE_LEFT | DECORATION_EDGE_RIGHT;
        info.priority       = 10;
        info.reserved       = false;
        info.desiredExtents = {{0, 0}, {0, 0}};
        return info;
    }

    void onPositioningReply(const SDecorationPositioningReply&) override {}

    eDecorationType getDecorationType() override {
        return DECORATION_CUSTOM;
    }

    eDecorationLayer getDecorationLayer() override {
        return DECORATION_LAYER_OVER;
    }

    uint64_t getDecorationFlags() override {
        return DECORATION_NON_SOLID;
    }

    std::string getDisplayName() override {
        return "GridlineSpark";
    }

    void updateWindow(PHLWINDOW) override {}

    void damageBorder() {
        if (isSessionLocked() || isDisplayOffOrInactive())
            return;

        const auto PWINDOW = m_pWindow.lock();
        if (!g_pHyprRenderer || !PWINDOW || !Desktop::View::validMapped(PWINDOW))
            return;

        if (!isWindowMonitorDpmsOn(PWINDOW))
            return;

        const int B    = winBorderSize(PWINDOW);
        const int effB = std::max(B, m_lastBorderSize);
        if (effB <= 0) {
            m_lastBorderSize = 0;
            m_lastDamagePad  = 2.0;
            return;
        }
        m_lastBorderSize = B;

        const double curPad = currentDamagePad();
        const double pad    = std::max(curPad, m_lastDamagePad);
        m_lastDamagePad     = curPad;

        const CBox   wb  = PWINDOW->getWindowMainSurfaceBox();
        const double rIn = std::clamp(winRounding(PWINDOW), 0.0, std::min(wb.w, wb.h) * 0.5);
        const double bx  = wb.x - effB - pad;
        const double by  = wb.y - effB - pad;
        const double bw  = wb.w + 2.0 * (effB + pad);
        const double bh  = wb.h + 2.0 * (effB + pad);
        const double t   = effB + rIn + 2.0 * pad;

        g_pHyprRenderer->damageBox(CBox{bx, by, bw, t});
        g_pHyprRenderer->damageBox(CBox{bx, by + bh - t, bw, t});
        g_pHyprRenderer->damageBox(CBox{bx, by, t, bh});
        g_pHyprRenderer->damageBox(CBox{bx + bw - t, by, t, bh});
    }

    void damageEntire() override {
        damageBorder();
    }

#if GRIDLINE_HYPRLAND_057
    void draw(Render::CRenderContext& ctx, PHLMONITOR pMonitor, float const& a, const Render::SWindowRenderPresentation& presentation) override {
#else
    void draw(PHLMONITOR pMonitor, float const& a) override {
#endif
        if (!g_bRunning || !pMonitor || !g_pHyprRenderer)
            return;

        if (isSessionLocked() || isDisplayOffOrInactive() || !pMonitor->m_dpmsStatus)
            return;

        const auto PWINDOW = m_pWindow.lock();
        if (!PWINDOW || !Desktop::View::validMapped(PWINDOW))
            return;

#if GRIDLINE_HYPRLAND_057
        if (PWINDOW->isHidden() || !presentation.alphaVisible)
            return;
#else
        if (!PWINDOW->visible() || PWINDOW->isHidden())
            return;
#endif

        const bool hideFS = g_pHideFullscreen ? g_pHideFullscreen->value() : true;
        if (hideFS && isWindowTrueFullscreen(PWINDOW))
            return;

        const auto FOCUS      = Desktop::focusState();
        const bool isActive   = FOCUS && FOCUS->isWindowActive(PWINDOW);
        const bool activeOnly = g_pActiveOnly ? g_pActiveOnly->value() : true;
        if (activeOnly && !isActive)
            return;

        const float inactiveMult = isActive ? 1.0f : (g_pInactiveOpacity ? std::clamp(g_pInactiveOpacity->value(), 0.0f, 1.0f) : 0.30f);
        if (inactiveMult <= 0.005f)
            return;

        const int B = winBorderSize(PWINDOW);
        if (B <= 0)
            return;

        const float cfgOpacity  = g_pOpacity ? std::clamp(g_pOpacity->value(), 0.0f, 1.0f) : 1.0f;
#if GRIDLINE_HYPRLAND_057
        const float effAlpha    = presentation.alpha;
#else
        const float effAlpha    = PWINDOW->effectiveAlpha();
#endif
        const float masterAlpha = a * effAlpha * cfgOpacity * inactiveMult;
        if (masterAlpha <= 0.005f)
            return;

        const CBox   wb    = PWINDOW->getWindowMainSurfaceBox();
        const double b     = static_cast<double>(B);
        const double ox    = wb.x - b;
        const double oy    = wb.y - b;
        const double ow    = wb.w + 2.0 * b;
        const double oh    = wb.h + 2.0 * b;
        const double rIn   = std::clamp(winRounding(PWINDOW), 0.0, std::min(wb.w, wb.h) * 0.5);
        const double rPow  = std::max(1.0, winRoundingPower(PWINDOW));
        const double scale = pMonitor->m_scale;

        constexpr double kHalfPi = 1.5707963267948966;

        // 8-piece clockwise perimeter: 4 straight segments + 4 quarter-circle corner arcs.
        // When rIn == 0, straight pieces span the full border and arc lengths are 0.
        const double rCenter = (rIn > 0.0) ? (rIn + 0.5 * b) : 0.0;
        const double arcLen  = (rIn > 0.0) ? (kHalfPi * rCenter) : 0.0;
        const double sH      = (rIn > 0.0) ? std::max(0.0, wb.w - 2.0 * rIn) : (ow - b);
        const double sV      = (rIn > 0.0) ? std::max(0.0, wb.h - 2.0 * rIn) : (oh - b);

        const double cxL = wb.x + rIn;
        const double cxR = wb.x + wb.w - rIn;
        const double cyT = wb.y + rIn;
        const double cyB = wb.y + wb.h - rIn;

        const double pieceLen[8] = {sH, arcLen, sV, arcLen, sH, arcLen, sV, arcLen};
        double       pieceStart[8];
        double       pieceEnd[8];
        double       accum = 0.0;
        for (int p = 0; p < 8; ++p) {
            pieceStart[p] = accum;
            accum += pieceLen[p];
            pieceEnd[p] = accum;
        }

        const double P = accum;
        if (P <= 1.0)
            return;

        // Read motion & comet parameters
        const double lapSec      = g_pLapSeconds ? std::clamp(static_cast<double>(g_pLapSeconds->value()), 0.5, 120.0) : 11.0;
        const int    dirVal      = g_pDirection ? static_cast<int>(g_pDirection->value()) : 1;
        const double dirSign     = (dirVal < 0) ? -1.0 : 1.0;
        const int    sparkCount  = g_pSparkCount ? std::clamp(static_cast<int>(g_pSparkCount->value()), 1, 4) : 1;
        const double tailFrac    = g_pTailFraction ? std::clamp(static_cast<double>(g_pTailFraction->value()), 0.02, 0.85) : 0.18;
        const float  tailFalloff = g_pTailFalloff ? std::clamp(g_pTailFalloff->value(), 0.5f, 5.0f) : 1.85f;
        const double tailLen     = tailFrac * P;
        const double headLenCfg  = g_pHeadLength ? std::clamp(static_cast<double>(g_pHeadLength->value()), 2.0, 40.0) : 8.0;
        const double headLen     = std::min(headLenCfg, tailLen * 0.5);
        const double tailBodyLen = std::max(1e-6, tailLen - headLen);
        const int    segments    = g_pSegments ? std::clamp(static_cast<int>(g_pSegments->value()), 16, 96) : 48;

        // Read glow parameters
        const bool   glowEnabled   = g_pGlowEnabled ? g_pGlowEnabled->value() : true;
        const double glowRadius    = g_pGlowRadius ? std::clamp(static_cast<double>(g_pGlowRadius->value()), 0.0, 24.0) : 10.0;
        const float  glowIntensity = g_pGlowIntensity ? std::clamp(g_pGlowIntensity->value(), 0.0f, 1.0f) : 0.45f;
        const double glowLenFrac   = g_pGlowLength ? std::clamp(static_cast<double>(g_pGlowLength->value()), 0.02, 0.5) : 0.14;
        const int    glowLayers    = g_pGlowLayers ? std::clamp(static_cast<int>(g_pGlowLayers->value()), 1, 6) : 4;
        const bool   glowActive    = glowEnabled && glowRadius > 0.01 && glowIntensity > 0.005f;
        const double glowLen       = glowLenFrac * P;
        const double glowLead      = 0.0;

        // Read colors
        const SRGB primCol = unpackColor(g_pColor, 0x00e5ffULL);
        const SRGB secCol  = unpackColor(g_pSecondaryColor, 0x0055aaULL);
        const SRGB headCol = unpackColor(g_pHeadColor, 0xf2faffULL);

        // Compute evenly spaced runner heads in [0, P)
        const auto   now      = std::chrono::steady_clock::now();
        const double elapsed  = std::chrono::duration<double>(now - g_startTime).count();
        const double rawPhase = std::fmod(elapsed / lapSec, 1.0);
        double       baseHead = (dirSign > 0.0) ? (rawPhase * P) : (std::fmod(1.0 - rawPhase, 1.0) * P);
        if (baseHead < 0.0)
            baseHead += P;

        double heads[4];
        for (int k = 0; k < sparkCount; ++k) {
            heads[k] = std::fmod(baseHead + static_cast<double>(k) * (P / static_cast<double>(sparkCount)), P);
            if (heads[k] < 0.0)
                heads[k] += P;
        }

        auto distBehind = [&](double head, double s) -> double {
            double d = std::fmod(dirSign * (head - s), P);
            if (d < 0.0)
                d += P;
            return d;
        };

        auto distAhead = [&](double head, double s) -> double {
            double d = std::fmod(dirSign * (s - head), P);
            if (d < 0.0)
                d += P;
            return d;
        };

        // Continuous dual-tone comet color + alpha at perimeter position `s` (max-alpha across runners)
        auto sampleComet = [&](double s) -> CHyprColor {
            CHyprColor best(0.0f, 0.0f, 0.0f, 0.0f);

            for (int k = 0; k < sparkCount; ++k) {
                const double d = distBehind(heads[k], s);
                if (d > tailLen)
                    continue;

                CHyprColor cand(0.0f, 0.0f, 0.0f, 0.0f);
                if (d <= headLen) {
                    const float tipFade = static_cast<float>(1.0 - (d / std::max(1e-6, headLen)) * 0.15);
                    cand                = CHyprColor(headCol.r, headCol.g, headCol.b, masterAlpha * tipFade);
                } else {
                    const float u        = std::clamp(static_cast<float>(1.0 - (d - headLen) / tailBodyLen), 0.0f, 1.0f);
                    const float segAlpha = std::pow(u, tailFalloff) * masterAlpha;

                    float r  = secCol.r + (primCol.r - secCol.r) * u;
                    float g  = secCol.g + (primCol.g - secCol.g) * u;
                    float bl = secCol.b + (primCol.b - secCol.b) * u;

                    float headMix = std::clamp((u - 0.65f) / 0.35f, 0.0f, 1.0f);
                    headMix       = headMix * headMix;

                    r  = r + (headCol.r - r) * headMix;
                    g  = g + (headCol.g - g) * headMix;
                    bl = bl + (headCol.b - bl) * headMix;

                    cand = CHyprColor(r, g, bl, segAlpha);
                }

                if (cand.a > best.a)
                    best = cand;
            }

            return best;
        };

        // Continuous outer glow longitudinal profile at perimeter position `s` (max-alpha across runners)
        auto sampleGlow = [&](double s) -> CHyprColor {
            if (!glowActive)
                return CHyprColor(0.0f, 0.0f, 0.0f, 0.0f);

            CHyprColor best(0.0f, 0.0f, 0.0f, 0.0f);

            for (int k = 0; k < sparkCount; ++k) {
                const double dB = distBehind(heads[k], s);
                const double dA = distAhead(heads[k], s);

                float intensity = 0.0f;
                float uCol      = 1.0f;

                if (dB <= glowLen) {
                    const float u = std::clamp(static_cast<float>(1.0 - dB / std::max(1e-6, glowLen)), 0.0f, 1.0f);
                    intensity     = std::pow(u, 1.6f);
                    uCol          = u;
                }
                if (glowLead > 1e-6 && dA <= glowLead) {
                    const float uLead   = std::clamp(static_cast<float>(1.0 - dA / glowLead), 0.0f, 1.0f);
                    const float leadInt = std::pow(uLead, 2.0f);
                    if (leadInt > intensity) {
                        intensity = leadInt;
                        uCol      = 1.0f;
                    }
                }

                if (intensity <= 0.001f)
                    continue;

                float r  = secCol.r + (primCol.r - secCol.r) * uCol;
                float g  = secCol.g + (primCol.g - secCol.g) * uCol;
                float bl = secCol.b + (primCol.b - secCol.b) * uCol;

                const float hm = std::clamp((uCol - 0.7f) / 0.3f, 0.0f, 1.0f) * 0.35f;
                r += (headCol.r - r) * hm;
                g += (headCol.g - g) * hm;
                bl += (headCol.b - bl) * hm;

                const float aGlow = intensity * glowIntensity * masterAlpha;
                if (aGlow > best.a)
                    best = CHyprColor(r, g, bl, aGlow);
            }

            return best;
        };

        auto emitRect = [&](double lx, double ly, double lw, double lh, const CHyprColor& col) {
            if (lw <= 0.0 || lh <= 0.0 || col.a <= 0.005f)
                return;

            CBox box{lx, ly, lw, lh};
            box.translate(-pMonitor->m_position).scale(scale);
#if GRIDLINE_HYPRLAND_057
            ctx.m_data.renderModif.applyToBox(box);
#else
            g_pHyprRenderer->m_renderData.renderModif.applyToBox(box);
#endif
            box.round();

            if (box.w <= 0.0 || box.h <= 0.0)
                return;

            CRectPassElement::SRectData data;
            data.box   = box;
            data.color = col;
            data.round = 0;
#if GRIDLINE_HYPRLAND_057
            (ctx.m_currentPass ? *ctx.m_currentPass : ctx.m_pass).add(makeUnique<CRectPassElement>(data));
#else
            g_pHyprRenderer->m_renderPass.add(makeUnique<CRectPassElement>(data));
#endif
        };

        auto emitPhysRect = [&](double px, double py, double pw, double ph, const CHyprColor& col) {
            if (pw <= 0.0 || ph <= 0.0 || col.a <= 0.005f)
                return;

            CBox pixBox{px, py, pw, ph};
#if GRIDLINE_HYPRLAND_057
            ctx.m_data.renderModif.applyToBox(pixBox);
#else
            g_pHyprRenderer->m_renderData.renderModif.applyToBox(pixBox);
#endif
            pixBox.round();
            if (pixBox.w <= 0.0 || pixBox.h <= 0.0)
                return;

            CRectPassElement::SRectData data;
            data.box   = pixBox;
            data.color = col;
            data.round = 0;
#if GRIDLINE_HYPRLAND_057
            (ctx.m_currentPass ? *ctx.m_currentPass : ctx.m_pass).add(makeUnique<CRectPassElement>(data));
#else
            g_pHyprRenderer->m_renderPass.add(makeUnique<CRectPassElement>(data));
#endif
        };

        auto emitStraightCometSpan = [&](double s0, double s1, const CHyprColor& col) {
            double len = s1 - s0;
            if (len <= 0.0 || col.a <= 0.005f)
                return;
            if (len > P)
                len = P;

            double start = std::fmod(s0, P);
            if (start < 0.0)
                start += P;

            auto emitNonWrapping = [&](double a0, double a1) {
                for (int p : {0, 2, 4, 6}) {
                    if (pieceLen[p] <= 0.0)
                        continue;

                    const double lo = std::max(a0, pieceStart[p]);
                    const double hi = std::min(a1, pieceEnd[p]);
                    if (hi <= lo)
                        continue;

                    const double u0 = lo - pieceStart[p];
                    const double u1 = hi - pieceStart[p];
                    const double d  = u1 - u0;

                    switch (p) {
                        case 0: // Top straight: left -> right
                            emitRect((rIn > 0.0 ? cxL : ox) + u0, oy, d, b, col);
                            break;
                        case 2: // Right straight: top -> bottom
                            emitRect(ox + ow - b, (rIn > 0.0 ? cyT : oy) + u0, b, d, col);
                            break;
                        case 4: // Bottom straight: right -> left
                            emitRect((rIn > 0.0 ? cxR : (ox + ow)) - u1, oy + oh - b, d, b, col);
                            break;
                        case 6: // Left straight: bottom -> top
                            emitRect(ox, (rIn > 0.0 ? cyB : (oy + oh)) - u1, b, d, col);
                            break;
                    }
                }
            };

            if (start + len <= P) {
                emitNonWrapping(start, start + len);
            } else {
                emitNonWrapping(start, P);
                emitNonWrapping(0.0, start + len - P);
            }
        };

        auto emitStraightGlowSpan = [&](double s0, double s1, const CHyprColor& gCol) {
            if (!glowActive || gCol.a <= 0.005f)
                return;

            double len = s1 - s0;
            if (len <= 0.0)
                return;
            if (len > P)
                len = P;

            double start = std::fmod(s0, P);
            if (start < 0.0)
                start += P;

            const double dr     = glowRadius / static_cast<double>(glowLayers);
            const double scaleH = (rIn > 0.0 || sH <= 0.0) ? 1.0 : (ow / sH);
            const double scaleV = (rIn > 0.0 || sV <= 0.0) ? 1.0 : (oh / sV);

            auto emitNonWrapping = [&](double a0, double a1) {
                for (int p : {0, 2, 4, 6}) {
                    if (pieceLen[p] <= 0.0)
                        continue;

                    const double lo = std::max(a0, pieceStart[p]);
                    const double hi = std::min(a1, pieceEnd[p]);
                    if (hi <= lo)
                        continue;

                    const double u0 = lo - pieceStart[p];
                    const double u1 = hi - pieceStart[p];

                    for (int j = 0; j < glowLayers; ++j) {
                        const float radialFalloff = std::pow(1.0f - (static_cast<float>(j) + 0.5f) / static_cast<float>(glowLayers), 1.8f);
                        const CHyprColor layerCol(gCol.r, gCol.g, gCol.b, gCol.a * radialFalloff);
                        if (layerCol.a <= 0.005f)
                            continue;

                        switch (p) {
                            case 0: { // Top outward
                                const double x0 = (rIn > 0.0 ? cxL : ox) + u0 * scaleH;
                                const double w  = (u1 - u0) * scaleH;
                                emitRect(x0, oy - static_cast<double>(j + 1) * dr, w, dr, layerCol);
                                break;
                            }
                            case 2: { // Right outward
                                const double y0 = (rIn > 0.0 ? cyT : oy) + u0 * scaleV;
                                const double h  = (u1 - u0) * scaleV;
                                emitRect(ox + ow + static_cast<double>(j) * dr, y0, dr, h, layerCol);
                                break;
                            }
                            case 4: { // Bottom outward
                                const double x1 = (rIn > 0.0 ? cxR : (ox + ow)) - u1 * scaleH;
                                const double w  = (u1 - u0) * scaleH;
                                emitRect(x1, oy + oh + static_cast<double>(j) * dr, w, dr, layerCol);
                                break;
                            }
                            case 6: { // Left outward
                                const double y1 = (rIn > 0.0 ? cyB : (oy + oh)) - u1 * scaleV;
                                const double h  = (u1 - u0) * scaleV;
                                emitRect(ox - static_cast<double>(j + 1) * dr, y1, dr, h, layerCol);
                                break;
                            }
                        }
                    }
                }
            };

            if (start + len <= P) {
                emitNonWrapping(start, start + len);
            } else {
                emitNonWrapping(start, P);
                emitNonWrapping(0.0, start + len - P);
            }
        };

        // -----------------------------------------------------------------
        // PASS 1: Outer Glow / Bloom Halo (drawn BEFORE comet so spark sits on top)
        // -----------------------------------------------------------------
        if (glowActive) {
            const int    glowSegs = std::clamp(segments / 2, 12, 32);
            const double spanLen  = glowLen + glowLead;

            if (spanLen * static_cast<double>(sparkCount) < P) {
                const double segLen = spanLen / static_cast<double>(glowSegs);
                for (int k = 0; k < sparkCount; ++k) {
                    const double startPos = (dirSign > 0.0) ? (heads[k] - glowLen) : heads[k];
                    for (int i = 0; i < glowSegs; ++i) {
                        const double s0   = startPos + static_cast<double>(i) * segLen;
                        const double s1   = s0 + segLen;
                        const double sMid = 0.5 * (s0 + s1);
                        emitStraightGlowSpan(s0, s1, sampleGlow(sMid));
                    }
                }
            } else {
                const int    totalSegs = std::max(glowSegs * sparkCount, 48);
                const double segLen    = P / static_cast<double>(totalSegs);
                for (int i = 0; i < totalSegs; ++i) {
                    const double s0   = static_cast<double>(i) * segLen;
                    const double s1   = s0 + segLen;
                    const double sMid = 0.5 * (s0 + s1);
                    emitStraightGlowSpan(s0, s1, sampleGlow(sMid));
                }
            }

            // Sharp corners (rIn == 0): quarter-circle outer bloom caps anchored at the 4 outer corners
            if (rIn <= 0.0) {
                const double glowRadPx = glowRadius * scale;
                const int    step      = (glowRadPx > 16.0) ? 2 : 1;

                auto drawSharpCornerGlow = [&](double cx, double cy, double sx, double sy, double sPos) {
                    const CHyprColor gCol = sampleGlow(sPos);
                    if (gCol.a <= 0.005f)
                        return;

                    const double cxPx   = (cx - pMonitor->m_position.x) * scale;
                    const double cyPx   = (cy - pMonitor->m_position.y) * scale;
                    const int    xStart = static_cast<int>(std::floor(cxPx + (sx > 0 ? 0.0 : -(glowRadPx + 1.0))));
                    const int    xEnd   = static_cast<int>(std::ceil(cxPx + (sx > 0 ? (glowRadPx + 1.0) : 0.0)));
                    const int    yStart = static_cast<int>(std::floor(cyPx + (sy > 0 ? 0.0 : -(glowRadPx + 1.0))));
                    const int    yEnd   = static_cast<int>(std::ceil(cyPx + (sy > 0 ? (glowRadPx + 1.0) : 0.0)));

                    for (int py = yStart; py < yEnd; py += step) {
                        for (int px = xStart; px < xEnd; px += step) {
                            const double dx = (static_cast<double>(px) + 0.5 * step) - cxPx;
                            const double dy = (static_cast<double>(py) + 0.5 * step) - cyPx;
                            if (dx * sx < 0.0 || dy * sy < 0.0)
                                continue;

                            const double dist = std::hypot(dx, dy);
                            if (dist >= glowRadPx)
                                continue;

                            const float radialFalloff = std::pow(std::clamp(static_cast<float>(1.0 - dist / glowRadPx), 0.0f, 1.0f), 1.8f);
                            const float pixAlpha      = gCol.a * radialFalloff;
                            if (pixAlpha <= 0.005f)
                                continue;

                            emitPhysRect(static_cast<double>(px), static_cast<double>(py), static_cast<double>(step), static_cast<double>(step),
                                         CHyprColor(gCol.r, gCol.g, gCol.b, pixAlpha));
                        }
                    }
                };

                drawSharpCornerGlow(ox + ow, oy, +1.0, -1.0, pieceStart[2]);
                drawSharpCornerGlow(ox + ow, oy + oh, +1.0, +1.0, pieceStart[4]);
                drawSharpCornerGlow(ox, oy + oh, -1.0, +1.0, pieceStart[6]);
                drawSharpCornerGlow(ox, oy, -1.0, -1.0, 0.0);
            }
        }

        // -----------------------------------------------------------------
        // PASS 2: Straight-Edge Comet (drawn ON TOP of outer glow, zero overlap)
        // -----------------------------------------------------------------
        if (tailLen * static_cast<double>(sparkCount) < P) {
            const double bodySegLen = tailBodyLen / static_cast<double>(segments);
            const int    headSegs   = (headLen > 6.0) ? 2 : 1;
            const double headSegLen = headLen / static_cast<double>(headSegs);

            for (int k = 0; k < sparkCount; ++k) {
                if (dirSign > 0.0) {
                    // CW: tail body [head - tailLen, head - headLen], head [head - headLen, head]
                    const double bodyStart = heads[k] - tailLen;
                    for (int i = 0; i < segments; ++i) {
                        const double s0   = bodyStart + static_cast<double>(i) * bodySegLen;
                        const double s1   = s0 + bodySegLen;
                        const double sMid = 0.5 * (s0 + s1);
                        emitStraightCometSpan(s0, s1, sampleComet(sMid));
                    }
                    const double headStart = heads[k] - headLen;
                    for (int i = 0; i < headSegs; ++i) {
                        const double s0   = headStart + static_cast<double>(i) * headSegLen;
                        const double s1   = s0 + headSegLen;
                        const double sMid = 0.5 * (s0 + s1);
                        emitStraightCometSpan(s0, s1, sampleComet(sMid));
                    }
                } else {
                    // CCW: head [head, head + headLen], tail body [head + headLen, head + tailLen]
                    for (int i = 0; i < headSegs; ++i) {
                        const double s0   = heads[k] + static_cast<double>(i) * headSegLen;
                        const double s1   = s0 + headSegLen;
                        const double sMid = 0.5 * (s0 + s1);
                        emitStraightCometSpan(s0, s1, sampleComet(sMid));
                    }
                    const double bodyStart = heads[k] + headLen;
                    for (int i = 0; i < segments; ++i) {
                        const double s0   = bodyStart + static_cast<double>(i) * bodySegLen;
                        const double s1   = s0 + bodySegLen;
                        const double sMid = 0.5 * (s0 + s1);
                        emitStraightCometSpan(s0, s1, sampleComet(sMid));
                    }
                }
            }
        } else {
            // Overlapping tails: uniform non-overlapping spans across [0, P)
            const int    totalSegs = std::max(segments * sparkCount, 96);
            const double segLen    = P / static_cast<double>(totalSegs);
            for (int i = 0; i < totalSegs; ++i) {
                const double s0   = static_cast<double>(i) * segLen;
                const double s1   = s0 + segLen;
                const double sMid = 0.5 * (s0 + s1);
                emitStraightCometSpan(s0, s1, sampleComet(sMid));
            }
        }

        // -----------------------------------------------------------------
        // PASS 3: Rounded Corners (rIn > 0) — outer SDF glow first, then 1x1 SDF border comet
        // -----------------------------------------------------------------
        auto drawCornerOnce = [&](int pieceIdx, double cx, double cy, double sx, double sy, double baseAngle) {
            if (arcLen <= 0.0)
                return;

            const double p0   = pieceStart[pieceIdx];
            const double p1   = pieceEnd[pieceIdx];
            const double pMid = 0.5 * (p0 + p1);

            auto cornerHasSignal = [&](bool forGlow) -> bool {
                const double maxBehind = forGlow ? glowLen : tailLen;
                const double maxAhead  = forGlow ? glowLead : 0.0;
                for (int k = 0; k < sparkCount; ++k) {
                    if (heads[k] >= p0 && heads[k] <= p1)
                        return true;
                    for (double s : {p0, pMid, p1}) {
                        if (distBehind(heads[k], s) <= maxBehind)
                            return true;
                        if (maxAhead > 0.0 && distAhead(heads[k], s) <= maxAhead)
                            return true;
                    }
                }
                return false;
            };

            const bool hasGlow  = glowActive && cornerHasSignal(true);
            const bool hasComet = cornerHasSignal(false);
            if (!hasGlow && !hasComet)
                return;

            const double rOut       = rIn + b;
            const double rInPx      = rIn * scale;
            const double rOutPx     = rOut * scale;
            const double glowRadPx  = glowRadius * scale;
            const double rGlowMaxPx = rOutPx + glowRadPx;
            const double cxPx       = (cx - pMonitor->m_position.x) * scale;
            const double cyPx       = (cy - pMonitor->m_position.y) * scale;

            auto evalAngleS = [&](double dx, double dy) -> double {
                double ang = std::atan2(dy, dx);
                while (ang < baseAngle - 0.5)
                    ang += 4.0 * kHalfPi;
                while (ang > baseAngle + kHalfPi + 0.5)
                    ang -= 4.0 * kHalfPi;
                const double tArc = std::clamp((ang - baseAngle) / kHalfPi, 0.0, 1.0);
                return p0 + tArc * arcLen;
            };

            // 3A. Outer SDF glow around rounded corner (drawn BEFORE border comet)
            if (hasGlow && glowRadPx > 0.5) {
                const int step   = (glowRadPx > 16.0) ? 2 : 1;
                const int xStart = static_cast<int>(std::floor(cxPx + (sx > 0 ? 0.0 : -(rGlowMaxPx + 1.0))));
                const int xEnd   = static_cast<int>(std::ceil(cxPx + (sx > 0 ? (rGlowMaxPx + 1.0) : 0.0)));
                const int yStart = static_cast<int>(std::floor(cyPx + (sy > 0 ? 0.0 : -(rGlowMaxPx + 1.0))));
                const int yEnd   = static_cast<int>(std::ceil(cyPx + (sy > 0 ? (rGlowMaxPx + 1.0) : 0.0)));

                for (int py = yStart; py < yEnd; py += step) {
                    for (int px = xStart; px < xEnd; px += step) {
                        const double dx = (static_cast<double>(px) + 0.5 * step) - cxPx;
                        const double dy = (static_cast<double>(py) + 0.5 * step) - cyPx;
                        if (dx * sx < 0.0 || dy * sy < 0.0)
                            continue;

                        const double ax   = std::abs(dx);
                        const double ay   = std::abs(dy);
                        const double dist = (std::abs(rPow - 2.0) < 0.01)
                                                ? std::hypot(ax, ay)
                                                : std::pow(std::pow(ax, rPow) + std::pow(ay, rPow), 1.0 / rPow);

                        if (dist <= rOutPx - 0.85 || dist >= rGlowMaxPx)
                            continue;

                        const double covOuter  = std::clamp(rOutPx - dist + 0.85, 0.0, 1.0);
                        const double covInner  = std::clamp(dist - rInPx + 0.35, 0.0, 1.0);
                        const double covBorder = covOuter * covInner;
                        const double glowMask  = 1.0 - covBorder;
                        if (glowMask <= 0.02)
                            continue;

                        const double radialDist    = std::max(0.0, dist - rOutPx);
                        const float  radialFalloff = std::pow(std::clamp(static_cast<float>(1.0 - radialDist / glowRadPx), 0.0f, 1.0f), 1.8f);
                        if (radialFalloff <= 0.005f)
                            continue;

                        const CHyprColor gCol = sampleGlow(evalAngleS(dx, dy));
                        const float      pixA = static_cast<float>(gCol.a * radialFalloff * glowMask);
                        if (pixA <= 0.005f)
                            continue;

                        emitPhysRect(static_cast<double>(px), static_cast<double>(py), static_cast<double>(step), static_cast<double>(step),
                                     CHyprColor(gCol.r, gCol.g, gCol.b, pixA));
                    }
                }
            }

            // 3B. Exact 1x1 physical-pixel SDF border comet (zero gaps, zero double-alpha seams)
            if (hasComet) {
                const int xStart = static_cast<int>(std::floor(cxPx + (sx > 0 ? 0.0 : -(rOutPx + 1.0))));
                const int xEnd   = static_cast<int>(std::ceil(cxPx + (sx > 0 ? (rOutPx + 1.0) : 0.0)));
                const int yStart = static_cast<int>(std::floor(cyPx + (sy > 0 ? 0.0 : -(rOutPx + 1.0))));
                const int yEnd   = static_cast<int>(std::ceil(cyPx + (sy > 0 ? (rOutPx + 1.0) : 0.0)));

                for (int py = yStart; py < yEnd; ++py) {
                    for (int px = xStart; px < xEnd; ++px) {
                        const double dx = (static_cast<double>(px) + 0.5) - cxPx;
                        const double dy = (static_cast<double>(py) + 0.5) - cyPx;

                        if (dx * sx < 0.0 || dy * sy < 0.0)
                            continue;

                        const double ax   = std::abs(dx);
                        const double ay   = std::abs(dy);
                        const double dist = (std::abs(rPow - 2.0) < 0.01)
                                                ? std::hypot(ax, ay)
                                                : std::pow(std::pow(ax, rPow) + std::pow(ay, rPow), 1.0 / rPow);

                        const double covOuter = std::clamp(rOutPx - dist + 0.85, 0.0, 1.0);
                        const double covInner = std::clamp(dist - rInPx + 0.35, 0.0, 1.0);
                        const double cov      = covOuter * covInner;
                        if (cov <= 0.02)
                            continue;

                        const CHyprColor col = sampleComet(evalAngleS(dx, dy));
                        if (col.a <= 0.005f)
                            continue;

                        emitPhysRect(static_cast<double>(px), static_cast<double>(py), 1.0, 1.0,
                                     CHyprColor(col.r, col.g, col.b, static_cast<float>(col.a * cov)));
                    }
                }
            }
        };

        drawCornerOnce(1, cxR, cyT, +1.0, -1.0, -kHalfPi);
        drawCornerOnce(3, cxR, cyB, +1.0, +1.0, 0.0);
        drawCornerOnce(5, cxL, cyB, -1.0, +1.0, kHalfPi);
        drawCornerOnce(7, cxL, cyT, -1.0, -1.0, 2.0 * kHalfPi);
    }

  private:
    PHLWINDOWREF m_pWindow;
    double       m_lastDamagePad  = 2.0;
    int          m_lastBorderSize = 0;
};

void damageWindowByPtr(const PHLWINDOW& pWindow) {
    if (!pWindow)
        return;
    for (auto* d : g_decos) {
        if (d && d->window() == pWindow) {
            d->damageBorder();
            return;
        }
    }
}

void damageAllDecos() {
    for (auto* d : g_decos) {
        if (d)
            d->damageBorder();
    }
}

void attachDecoration(PHLWINDOW pWindow) {
    if (!pWindow || !PHANDLE)
        return;

#if GRIDLINE_HYPRLAND_057
    for (const auto& d : pWindow->presentation().decorations()) {
        if (d && d->getDisplayName() == "GridlineSpark")
            return;
    }

    HyprlandAPI::addWindowDecoration(PHANDLE, pWindow, makeShared<CGridlineSparkDeco>(pWindow));
#else
    for (const auto& d : pWindow->m_windowDecorations) {
        if (d && d->getDisplayName() == "GridlineSpark")
            return;
    }

    HyprlandAPI::addWindowDecoration(PHANDLE, pWindow, makeUnique<CGridlineSparkDeco>(pWindow));
#endif
}

void onAnimTimer(SP<CEventLoopTimer> self, void*) {
    if (!g_bRunning)
        return;

    const int fps        = g_pFps ? std::clamp(static_cast<int>(g_pFps->value()), 15, 144) : 60;
    const int intervalMs = std::max(1, static_cast<int>(std::lround(1000.0 / static_cast<double>(fps))));

    // Pause animation damage while the session is locked, VT is inactive, or
    // displays are in DPMS off — continuous damageBox() calls keep scheduling
    // frames and prevent monitors from staying asleep on the lock screen.
    if (isSessionLocked() || isDisplayOffOrInactive()) {
        if (self)
            self->updateTimeout(std::chrono::milliseconds(500));
        return;
    }

    const float cfgOpacity = g_pOpacity ? std::clamp(g_pOpacity->value(), 0.0f, 1.0f) : 1.0f;
    const bool  isMuted    = cfgOpacity <= 0.005f;
    if (isMuted) {
        if (!g_lastMuted) {
            g_lastMuted = true;
            damageAllDecos();
        }
        if (self)
            self->updateTimeout(std::chrono::milliseconds(250));
        return;
    }
    g_lastMuted = false;

    if (self)
        self->updateTimeout(std::chrono::milliseconds(intervalMs));

    const bool  activeOnly      = g_pActiveOnly ? g_pActiveOnly->value() : true;
    const float inactiveOpacity = g_pInactiveOpacity ? std::clamp(g_pInactiveOpacity->value(), 0.0f, 1.0f) : 0.30f;
    const bool  hideFS          = g_pHideFullscreen ? g_pHideFullscreen->value() : true;

    // One-shot flush of all windows when active_only flips false -> true so inactive sparks clear cleanly
    if (activeOnly && !g_lastActiveOnly)
        damageAllDecos();
    g_lastActiveOnly = activeOnly;

    const auto FOCUS   = Desktop::focusState();
    const auto PWINDOW = FOCUS ? FOCUS->window() : nullptr;

    if (activeOnly) {
        const auto PREV = g_lastActiveWindow.lock();
        if (PREV && PREV != PWINDOW)
            damageWindowByPtr(PREV);

        g_lastActiveWindow = PWINDOW;

        if (PWINDOW && Desktop::View::validMapped(PWINDOW) && winIsVisible(PWINDOW) && winBorderSize(PWINDOW) > 0 && isWindowMonitorDpmsOn(PWINDOW)) {
            if (!(hideFS && isWindowTrueFullscreen(PWINDOW)))
                damageWindowByPtr(PWINDOW);
        }
    } else {
        g_lastActiveWindow = PWINDOW;

        for (auto* d : g_decos) {
            if (!d)
                continue;
            const auto w = d->window();
            if (!w || !Desktop::View::validMapped(w) || !winIsVisible(w) || winBorderSize(w) <= 0 || !isWindowMonitorDpmsOn(w))
                continue;
            if (hideFS && isWindowTrueFullscreen(w))
                continue;
            const bool isActive = FOCUS && FOCUS->isWindowActive(w);
            if (isActive || inactiveOpacity > 0.005f)
                d->damageBorder();
        }
    }
}

} // namespace

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    PHANDLE          = handle;
    g_bRunning       = true;
    g_lastActiveOnly = true;
    g_lastMuted      = false;

    // Motion & Count
    g_pLapSeconds = Config::Values::makeConfigValue<Config::Values::CFloatValue>(
        "plugin:gridline_spark:lap_seconds", "Seconds per full perimeter lap", 11.0f, {.min = 0.5f, .max = 120.0f});
    g_pDirection = Config::Values::makeConfigValue<Config::Values::CIntValue>(
        "plugin:gridline_spark:direction", "Travel direction: 1 for clockwise, -1 for counter-clockwise", 1, {.min = -1, .max = 1});
    g_pSparkCount = Config::Values::makeConfigValue<Config::Values::CIntValue>(
        "plugin:gridline_spark:spark_count", "Number of evenly spaced spark runners", 1, {.min = 1, .max = 4});
    g_pFps = Config::Values::makeConfigValue<Config::Values::CIntValue>(
        "plugin:gridline_spark:fps", "Animation refresh cadence in frames per second", 60, {.min = 15, .max = 144});

    // Comet & Color
    g_pColor = Config::Values::makeConfigValue<Config::Values::CColorValue>(
        "plugin:gridline_spark:color", "Primary comet tail RGB color near the head", 0x00e5ff);
    g_pSecondaryColor = Config::Values::makeConfigValue<Config::Values::CColorValue>(
        "plugin:gridline_spark:secondary_color", "Secondary tail-end RGB color for dual-tone drop-off", 0x0055aa);
    g_pHeadColor = Config::Values::makeConfigValue<Config::Values::CColorValue>(
        "plugin:gridline_spark:head_color", "Spark head core RGB color", 0xf2faff);
    g_pOpacity = Config::Values::makeConfigValue<Config::Values::CFloatValue>(
        "plugin:gridline_spark:opacity", "Master alpha multiplier for spark and glow", 1.0f, {.min = 0.0f, .max = 1.0f});
    g_pTailFraction = Config::Values::makeConfigValue<Config::Values::CFloatValue>(
        "plugin:gridline_spark:tail_fraction", "Comet tail length as fraction of perimeter", 0.18f, {.min = 0.02f, .max = 0.85f});
    g_pTailFalloff = Config::Values::makeConfigValue<Config::Values::CFloatValue>(
        "plugin:gridline_spark:tail_falloff", "Exponential alpha drop-off curve for comet tail", 1.85f, {.min = 0.5f, .max = 5.0f});
    g_pHeadLength = Config::Values::makeConfigValue<Config::Values::CFloatValue>(
        "plugin:gridline_spark:head_length", "Spark head core length in logical pixels", 8.0f, {.min = 2.0f, .max = 40.0f});
    g_pSegments = Config::Values::makeConfigValue<Config::Values::CIntValue>(
        "plugin:gridline_spark:segments", "Straight-edge subdivisions per runner", 48, {.min = 16, .max = 96});

    // Outer Glow / Bloom Halo
    g_pGlowEnabled = Config::Values::makeConfigValue<Config::Values::CBoolValue>(
        "plugin:gridline_spark:glow_enabled", "Enable outer bloom halo beyond the window border", true);
    g_pGlowRadius = Config::Values::makeConfigValue<Config::Values::CFloatValue>(
        "plugin:gridline_spark:glow_radius", "Outward bloom reach in logical pixels", 10.0f, {.min = 0.0f, .max = 24.0f});
    g_pGlowIntensity = Config::Values::makeConfigValue<Config::Values::CFloatValue>(
        "plugin:gridline_spark:glow_intensity", "Peak alpha multiplier for outer bloom layers", 0.45f, {.min = 0.0f, .max = 1.0f});
    g_pGlowLength = Config::Values::makeConfigValue<Config::Values::CFloatValue>(
        "plugin:gridline_spark:glow_length", "Longitudinal bloom span as fraction of perimeter", 0.14f, {.min = 0.02f, .max = 0.5f});
    g_pGlowLayers = Config::Values::makeConfigValue<Config::Values::CIntValue>(
        "plugin:gridline_spark:glow_layers", "Concentric outward bloom shells on straight edges", 4, {.min = 1, .max = 6});

    // Window Behavior
    g_pActiveOnly = Config::Values::makeConfigValue<Config::Values::CBoolValue>(
        "plugin:gridline_spark:active_only", "Render spark only on the active window", true);
    g_pInactiveOpacity = Config::Values::makeConfigValue<Config::Values::CFloatValue>(
        "plugin:gridline_spark:inactive_opacity", "Alpha multiplier for inactive windows when active_only is false", 0.30f, {.min = 0.0f, .max = 1.0f});
    g_pHideFullscreen = Config::Values::makeConfigValue<Config::Values::CBoolValue>(
        "plugin:gridline_spark:hide_fullscreen", "Hide spark on true fullscreen windows", true);

    HyprlandAPI::addConfigValueV2(PHANDLE, g_pLapSeconds);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_pDirection);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_pSparkCount);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_pFps);

    HyprlandAPI::addConfigValueV2(PHANDLE, g_pColor);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_pSecondaryColor);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_pHeadColor);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_pOpacity);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_pTailFraction);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_pTailFalloff);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_pHeadLength);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_pSegments);

    HyprlandAPI::addConfigValueV2(PHANDLE, g_pGlowEnabled);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_pGlowRadius);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_pGlowIntensity);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_pGlowLength);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_pGlowLayers);

    HyprlandAPI::addConfigValueV2(PHANDLE, g_pActiveOnly);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_pInactiveOpacity);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_pHideFullscreen);

    if (const auto& ws = Desktop::windowState()) {
        for (const auto& w : ws->windows()) {
            if (Desktop::View::validMapped(w))
                attachDecoration(w);
        }
    }

    if (const auto& bus = Event::bus()) {
        g_openWindowListener   = bus->m_events.window.open.listen([](PHLWINDOW w) { attachDecoration(w); });
        g_configReloadListener = bus->m_events.config.reloaded.listen([]() {
            if (g_bRunning && !isSessionLocked() && !isDisplayOffOrInactive())
                damageAllDecos();
        });
        g_fullscreenListener   = bus->m_events.window.fullscreen.listen([](PHLWINDOW w) { damageWindowByPtr(w); });
    }

    if (g_pSessionLockManager) {
        g_sessionUnlockListener = g_pSessionLockManager->m_events.unlock.listen([]() {
            if (g_bRunning && g_pAnimTimer)
                g_pAnimTimer->updateTimeout(std::chrono::milliseconds(16));
        });
    }

    if (g_pEventLoopManager) {
        const int fps        = g_pFps ? std::clamp(static_cast<int>(g_pFps->value()), 15, 144) : 60;
        const int intervalMs = std::max(1, static_cast<int>(std::lround(1000.0 / static_cast<double>(fps))));
        g_pAnimTimer         = makeShared<CEventLoopTimer>(std::chrono::milliseconds(intervalMs), onAnimTimer, nullptr);
        g_pEventLoopManager->addTimer(g_pAnimTimer);
    }

    return {"gridline-spark", "1D glowing border spark, dual-tone comet tail, and outer bloom for Gridline themes", "Gridline", "2.0"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    g_bRunning = false;

    if (g_pAnimTimer) {
        g_pAnimTimer->cancel();
        if (g_pEventLoopManager)
            g_pEventLoopManager->removeTimer(g_pAnimTimer);
        g_pAnimTimer.reset();
    }

    g_openWindowListener.reset();
    g_configReloadListener.reset();
    g_fullscreenListener.reset();
    g_sessionUnlockListener.reset();

    damageAllDecos();
    g_lastActiveWindow.reset();

    auto decosCopy = g_decos;
    for (auto* d : decosCopy) {
        if (d)
            HyprlandAPI::removeWindowDecoration(PHANDLE, d);
    }
    g_decos.clear();

    g_pLapSeconds.reset();
    g_pDirection.reset();
    g_pSparkCount.reset();
    g_pFps.reset();

    g_pColor.reset();
    g_pSecondaryColor.reset();
    g_pHeadColor.reset();
    g_pOpacity.reset();
    g_pTailFraction.reset();
    g_pTailFalloff.reset();
    g_pHeadLength.reset();
    g_pSegments.reset();

    g_pGlowEnabled.reset();
    g_pGlowRadius.reset();
    g_pGlowIntensity.reset();
    g_pGlowLength.reset();
    g_pGlowLayers.reset();

    g_pActiveOnly.reset();
    g_pInactiveOpacity.reset();
    g_pHideFullscreen.reset();
}
