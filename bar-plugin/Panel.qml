import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Panel {
  id: root

  // ------------------------------------------------------------------ theme
  property string activeThemeName: ""
  readonly property bool isGridlineTheme: activeThemeName.indexOf("gridline") === 0

  visible: root.isGridlineTheme
  implicitWidth: root.isGridlineTheme ? button.implicitWidth : 0
  implicitHeight: root.isGridlineTheme ? button.implicitHeight : 0

  onIsGridlineThemeChanged: {
    if (!isGridlineTheme && opened) close()
  }

  // ------------------------------------------------------------------ state
  // Motion
  property real lapSeconds: 11.0
  property int sparkCount: 1
  property int direction: 1
  property int fps: 60
  property bool activeOnly: true
  property real inactiveOpacity: 0.30
  property bool hideFullscreen: true

  // Glow
  property bool glowEnabled: true
  property real glowRadius: 10.0
  property real glowIntensity: 0.45
  property real glowLength: 0.14
  property int glowLayers: 4

  // Comet
  property real sparkOpacity: 1.0
  property real tailFraction: 0.18
  property real tailFalloff: 1.85
  property real headLength: 8.0
  property int segments: 48

  // Color & Palette state
  property real currentHue: 186.1
  property string currentColor: "#00e5ff"
  property string currentSecondaryColor: "#0055aa"
  property string currentHeadColor: "#f2faff"
  property string currentBorderSecondary: "#0088cc"

  // User color overrides from gridline-spark.conf
  property string customColor: ""
  property string customSecondaryColor: ""
  property string customHeadColor: ""

  // UI & mute memory
  property real savedOpacity: 1.0
  property int activeTab: 0 // 0: Color, 1: Motion, 2: Glow, 3: Comet
  readonly property bool sparkEnabled: sparkOpacity > 0.01

  // Subprocess coalescing
  property string _pendingLua: ""
  property string _pendingSaveText: ""
  property string _pendingApplyHex: ""
  property bool _suppressFileReload: false

  readonly property string _configHome: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
  readonly property string _stateHome: Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")
  readonly property string _confPath: _configHome + "/omarchy/gridline-spark.conf"
  readonly property string _themePath: _stateHome + "/omarchy/current/theme.name"

  // Presets
  readonly property var colorPresets: [
    { id: "cyan",    label: "Electric Cyan",  short: "Cyan",    hue: 186.1, hex: "#00e5ff", secHex: "#0055aa", headHex: "#f2faff" },
    { id: "crimson", label: "Signal Crimson", short: "Crimson", hue: 351.4, hex: "#ff2e4c", secHex: "#8a1024", headHex: "#fff5f7" },
    { id: "solar",   label: "Solar Amber",    short: "Solar",   hue: 33.7,  hex: "#ff9e22", secHex: "#8f4700", headHex: "#fffaf0" },
    { id: "matrix",  label: "Matrix Neon",    short: "Matrix",  hue: 144.0, hex: "#00ff66", secHex: "#005522", headHex: "#f0fff4" },
    { id: "magenta", label: "Laser Magenta",  short: "Magenta", hue: 287.0, hex: "#e066ff", secHex: "#5c1080", headHex: "#faf0ff" }
  ]

  readonly property var motionPresets: [
    { id: "subtle",   label: "Subtle",   lap: 16.0, glowRadius: 6.0,  glowIntensity: 0.25, tailFraction: 0.12, sparkCount: 1 },
    { id: "balanced", label: "Balanced", lap: 11.0, glowRadius: 10.0, glowIntensity: 0.45, tailFraction: 0.18, sparkCount: 1 },
    { id: "twin",     label: "Twin",     lap: 13.0, glowRadius: 10.0, glowIntensity: 0.45, tailFraction: 0.16, sparkCount: 2 },
    { id: "pulse",    label: "Pulse",    lap: 5.5,  glowRadius: 16.0, glowIntensity: 0.75, tailFraction: 0.26, sparkCount: 1 }
  ]

  readonly property string variantLabel: {
    for (var i = 0; i < colorPresets.length; i++) {
      var p = colorPresets[i]
      if (currentColor.toLowerCase() === p.hex.toLowerCase() || Math.abs(currentHue - p.hue) < 2.0) {
        return p.short
      }
    }
    return currentColor.toUpperCase()
  }

  // ------------------------------------------------------------------ helpers
  function near(a, b, eps) {
    return Math.abs(a - b) <= (eps || 0.011)
  }

  function motionPresetMatches(p) {
    return near(root.lapSeconds, p.lap, 0.06)
      && near(root.glowRadius, p.glowRadius, 0.2)
      && near(root.glowIntensity, p.glowIntensity, 0.02)
      && near(root.tailFraction, p.tailFraction, 0.015)
      && root.sparkCount === p.sparkCount
  }

  function parseBool(raw, fallback) {
    var s = String(raw || "").trim().toLowerCase()
    if (s === "true" || s === "1" || s === "yes" || s === "on") return true
    if (s === "false" || s === "0" || s === "no" || s === "off") return false
    return fallback
  }

  // ------------------------------------------------------------------ color math
  function hslToRgb(h, s, l) {
    h = ((h % 360) + 360) % 360
    var c = (1 - Math.abs(2 * l - 1)) * s
    var hp = h / 60
    var x = c * (1 - Math.abs((hp % 2) - 1))
    var r1 = 0, g1 = 0, b1 = 0
    if (hp >= 0 && hp < 1) { r1 = c; g1 = x; }
    else if (hp >= 1 && hp < 2) { r1 = x; g1 = c; }
    else if (hp >= 2 && hp < 3) { g1 = c; b1 = x; }
    else if (hp >= 3 && hp < 4) { g1 = x; b1 = c; }
    else if (hp >= 4 && hp < 5) { r1 = x; b1 = c; }
    else { r1 = c; b1 = x; }
    var m = l - c / 2
    return {
      r: Util.clamp(r1 + m, 0, 1),
      g: Util.clamp(g1 + m, 0, 1),
      b: Util.clamp(b1 + m, 0, 1)
    }
  }

  function rgbToHex(rgb) {
    var r = Math.round(rgb.r * 255).toString(16).padStart(2, '0')
    var g = Math.round(rgb.g * 255).toString(16).padStart(2, '0')
    var b = Math.round(rgb.b * 255).toString(16).padStart(2, '0')
    return "#" + r + g + b
  }

  function hexToRgb(hexStr) {
    var clean = String(hexStr || "").replace(/^#/, "").replace(/^0x/i, "").trim()
    if (clean.length === 3) {
      clean = clean[0] + clean[0] + clean[1] + clean[1] + clean[2] + clean[2]
    }
    if (clean.length !== 6) return { r: 0, g: 0.898, b: 1.0 }
    return {
      r: parseInt(clean.slice(0, 2), 16) / 255,
      g: parseInt(clean.slice(2, 4), 16) / 255,
      b: parseInt(clean.slice(4, 6), 16) / 255
    }
  }

  function rgbToHsl(r, g, b) {
    var max = Math.max(r, g, b), min = Math.min(r, g, b)
    var h = 0, s = 0, l = (max + min) / 2
    if (max !== min) {
      var d = max - min
      s = l > 0.5 ? d / (2 - max - min) : d / (max + min)
      switch (max) {
        case r: h = ((g - b) / d + (g < b ? 6 : 0)) * 60; break
        case g: h = ((b - r) / d + 2) * 60; break
        case b: h = ((r - g) / d + 4) * 60; break
      }
    }
    return { h: h, s: s, l: l }
  }

  function derivePaletteFromHue(h) {
    // Check preset exact matches first
    for (var i = 0; i < colorPresets.length; i++) {
      var p = colorPresets[i]
      if (Math.abs(h - p.hue) < 1.0) {
        var analogBorderRgb = hslToRgb((p.hue + 25) % 360, 1.0, 0.40)
        return {
          hue: p.hue,
          primary: p.hex,
          secondary: p.secHex,
          head: p.headHex,
          borderSecondary: rgbToHex(analogBorderRgb)
        }
      }
    }

    // Dynamic derivation (S = 100%, L = 50% for accent)
    var primRgb = hslToRgb(h, 1.0, 0.50)
    var primHex = rgbToHex(primRgb)

    // Deep secondary tone for comet tail dropoff (S = 100%, L = 28%)
    var secRgb = hslToRgb(h, 1.0, 0.28)
    var secHex = rgbToHex(secRgb)

    // Ice-white spark core
    var headRgb = hslToRgb(h, 0.30, 0.98)
    var headHex = rgbToHex(headRgb)

    // Active border dual-tone secondary (+25 deg analog)
    var analogRgb = hslToRgb((h + 25) % 360, 1.0, 0.40)

    return {
      hue: h,
      primary: primHex,
      secondary: secHex,
      head: headHex,
      borderSecondary: rgbToHex(analogRgb)
    }
  }

  function setLiveHue(h) {
    currentHue = h
    var pal = derivePaletteFromHue(h)
    currentColor = pal.primary
    currentSecondaryColor = pal.secondary
    currentHeadColor = pal.head
    currentBorderSecondary = pal.borderSecondary
    pushLiveColors(pal.primary, pal.secondary, pal.head, pal.borderSecondary)
  }

  function setLiveHex(hexStr) {
    var clean = String(hexStr || "").trim()
    if (!/^#?[0-9a-fA-F]{6}$/.test(clean)) return
    if (!clean.startsWith("#")) clean = "#" + clean
    clean = clean.toLowerCase()

    var rgb = hexToRgb(clean)
    var hsl = rgbToHsl(rgb.r, rgb.g, rgb.b)
    currentHue = Math.round(hsl.h * 10) / 10
    currentColor = clean

    // Secondary & Head derivation
    var secRgb = hslToRgb(hsl.h, 1.0, 0.28)
    currentSecondaryColor = rgbToHex(secRgb)
    var headRgb = hslToRgb(hsl.h, 0.30, 0.98)
    currentHeadColor = rgbToHex(headRgb)

    var analogRgb = hslToRgb((hsl.h + 25) % 360, 1.0, 0.40)
    currentBorderSecondary = rgbToHex(analogRgb)

    pushLiveColors(currentColor, currentSecondaryColor, currentHeadColor, currentBorderSecondary)
  }

  function commitColor(hexStr) {
    var clean = String(hexStr || "").trim()
    if (!/^#?[0-9a-fA-F]{6}$/.test(clean)) return
    if (!clean.startsWith("#")) clean = "#" + clean
    clean = clean.toLowerCase()

    setLiveHex(clean)
    customColor = "0x" + clean.replace("#", "")
    customSecondaryColor = "0x" + currentSecondaryColor.replace("#", "")
    customHeadColor = "0x" + currentHeadColor.replace("#", "")
    saveConfig()
    dispatchThemeApply(clean)
  }

  function applyColorPreset(preset) {
    currentHue = preset.hue
    currentColor = preset.hex
    currentSecondaryColor = preset.secHex
    currentHeadColor = preset.headHex
    customColor = "0x" + preset.hex.replace("#", "")
    customSecondaryColor = "0x" + preset.secHex.replace("#", "")
    customHeadColor = "0x" + preset.headHex.replace("#", "")

    var analogBorderRgb = hslToRgb((preset.hue + 25) % 360, 1.0, 0.40)
    currentBorderSecondary = rgbToHex(analogBorderRgb)

    pushLiveColors(currentColor, currentSecondaryColor, currentHeadColor, currentBorderSecondary)
    saveConfig()
    dispatchThemeApply(preset.hex)
  }

  // ------------------------------------------------------------------ IPC & Persistence
  function pushLiveColors(primHex, secHex, headHex, borderSecHex) {
    var p = primHex.replace(/^#/, "").toLowerCase()
    var s = secHex.replace(/^#/, "").toLowerCase()
    var h = headHex.replace(/^#/, "").toLowerCase()
    var b = (borderSecHex || secHex).replace(/^#/, "").toLowerCase()

    var lua = 'hl.config({ general = { col = { active_border = { colors = { "rgba(' + p + 'ee)", "rgba(' + b + 'ee)" }, angle = 45 } } }, plugin = { gridline_spark = { color = 0x' + p + ', secondary_color = 0x' + s + ', head_color = 0x' + h + ' } } })'

    if (hyprProc.running) {
      _pendingLua = lua
      return
    }
    hyprProc.command = ["hyprctl", "eval", lua]
    hyprProc.running = true
  }

  function dispatchThemeApply(hexStr) {
    var installedScript = root._configHome + "/omarchy/themes/gridline/tools/gridline-apply-color"
    var currentThemeScript = root._stateHome + "/omarchy/current/theme/tools/gridline-apply-color"

    if (applyProc.running) {
      _pendingApplyHex = hexStr
      return
    }

    applyProc.command = [
      "bash", "-c",
      'if [[ -x "$1" ]]; then exec "$1" "$3"; elif [[ -x "$2" ]]; then exec "$2" "$3"; fi',
      "bash",
      installedScript,
      currentThemeScript,
      hexStr
    ]
    applyProc.running = true
  }

  function loadDefaults() {
    lapSeconds = 11.0
    sparkCount = 1
    direction = 1
    fps = 60
    activeOnly = true
    inactiveOpacity = 0.30
    hideFullscreen = true

    glowEnabled = true
    glowRadius = 10.0
    glowIntensity = 0.45
    glowLength = 0.14
    glowLayers = 4

    sparkOpacity = 1.0
    savedOpacity = 1.0
    tailFraction = 0.18
    tailFalloff = 1.85
    headLength = 8.0
    segments = 48
  }

  function parseConfigText(raw) {
    loadDefaults()
    customColor = ""
    customSecondaryColor = ""
    customHeadColor = ""

    var lines = String(raw || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i].trim()
      if (!line || line.startsWith("#")) continue
      var eqIdx = line.indexOf("=")
      if (eqIdx < 0) continue

      var key = line.slice(0, eqIdx).trim()
      var val = line.slice(eqIdx + 1).trim()
      if (val.startsWith("#")) {
        val = val.replace(/\s+#.*$/, "").trim()
      } else {
        var hashIdx = val.indexOf("#")
        if (hashIdx >= 0) val = val.slice(0, hashIdx).trim()
      }
      if (!key || !val) continue

      var num = Number(val)
      if (key === "lap_seconds" && isFinite(num)) lapSeconds = Util.clamp(num, 1.0, 30.0)
      else if (key === "spark_count" && isFinite(num)) sparkCount = Math.round(Util.clamp(num, 1, 4))
      else if (key === "direction" && isFinite(num)) direction = num < 0 ? -1 : 1
      else if (key === "fps" && isFinite(num)) fps = Math.round(Util.clamp(num, 15, 144))
      else if (key === "active_only") activeOnly = parseBool(val, true)
      else if (key === "inactive_opacity" && isFinite(num)) inactiveOpacity = Util.clamp(num, 0.0, 1.0)
      else if (key === "hide_fullscreen") hideFullscreen = parseBool(val, true)
      else if (key === "glow_enabled") glowEnabled = parseBool(val, true)
      else if (key === "glow_radius" && isFinite(num)) glowRadius = Util.clamp(num, 0.0, 24.0)
      else if (key === "glow_intensity" && isFinite(num)) glowIntensity = Util.clamp(num, 0.0, 1.0)
      else if (key === "glow_length" && isFinite(num)) glowLength = Util.clamp(num, 0.02, 0.50)
      else if (key === "glow_layers" && isFinite(num)) glowLayers = Math.round(Util.clamp(num, 1, 6))
      else if (key === "opacity" && isFinite(num)) {
        sparkOpacity = Util.clamp(num, 0.0, 1.0)
        if (sparkOpacity > 0.01) savedOpacity = sparkOpacity
      }
      else if (key === "tail_fraction" && isFinite(num)) tailFraction = Util.clamp(num, 0.02, 0.85)
      else if (key === "tail_falloff" && isFinite(num)) tailFalloff = Util.clamp(num, 0.5, 5.0)
      else if (key === "head_length" && isFinite(num)) headLength = Util.clamp(num, 2.0, 40.0)
      else if (key === "segments" && isFinite(num)) segments = Math.round(Util.clamp(num, 16, 96))
      else if (key === "color" && /^(0[xX][0-9a-fA-F]{6}|#[0-9a-fA-F]{6})$/.test(val)) {
        customColor = val
        var hex = val.replace(/^0x/i, "#")
        var rgb = hexToRgb(hex)
        var hsl = rgbToHsl(rgb.r, rgb.g, rgb.b)
        currentHue = Math.round(hsl.h * 10) / 10
        currentColor = hex
      }
      else if (key === "secondary_color" && /^(0[xX][0-9a-fA-F]{6}|#[0-9a-fA-F]{6})$/.test(val)) {
        customSecondaryColor = val
        currentSecondaryColor = val.replace(/^0x/i, "#")
      }
      else if (key === "head_color" && /^(0[xX][0-9a-fA-F]{6}|#[0-9a-fA-F]{6})$/.test(val)) {
        customHeadColor = val
        currentHeadColor = val.replace(/^0x/i, "#")
      }
    }
  }

  function fmtFloat(n, decimals) {
    return Number(n).toFixed(decimals)
  }

  function buildHyprlandLua() {
    return "hl.config({ plugin = { gridline_spark = { "
      + "lap_seconds = " + fmtFloat(lapSeconds, 2) + ", "
      + "direction = " + direction + ", "
      + "spark_count = " + sparkCount + ", "
      + "fps = " + fps + ", "
      + "opacity = " + fmtFloat(sparkOpacity, 2) + ", "
      + "tail_fraction = " + fmtFloat(tailFraction, 2) + ", "
      + "tail_falloff = " + fmtFloat(tailFalloff, 2) + ", "
      + "head_length = " + fmtFloat(headLength, 1) + ", "
      + "segments = " + segments + ", "
      + "glow_enabled = " + (glowEnabled ? "true" : "false") + ", "
      + "glow_radius = " + fmtFloat(glowRadius, 1) + ", "
      + "glow_intensity = " + fmtFloat(glowIntensity, 2) + ", "
      + "glow_length = " + fmtFloat(glowLength, 2) + ", "
      + "glow_layers = " + glowLayers + ", "
      + "active_only = " + (activeOnly ? "true" : "false") + ", "
      + "inactive_opacity = " + fmtFloat(inactiveOpacity, 2) + ", "
      + "hide_fullscreen = " + (hideFullscreen ? "true" : "false")
      + " } } })"
  }

  function buildConfigText() {
    var out = [
      "# Gridline Spark — Managed by Gridline Spark bar widget",
      "# Motion",
      "lap_seconds = " + fmtFloat(lapSeconds, 2),
      "direction = " + direction,
      "spark_count = " + sparkCount,
      "fps = " + fps,
      "active_only = " + (activeOnly ? "true" : "false"),
      "inactive_opacity = " + fmtFloat(inactiveOpacity, 2),
      "hide_fullscreen = " + (hideFullscreen ? "true" : "false"),
      "",
      "# Glow",
      "glow_enabled = " + (glowEnabled ? "true" : "false"),
      "glow_radius = " + fmtFloat(glowRadius, 1),
      "glow_intensity = " + fmtFloat(glowIntensity, 2),
      "glow_length = " + fmtFloat(glowLength, 2),
      "glow_layers = " + glowLayers,
      "",
      "# Comet",
      "opacity = " + fmtFloat(sparkOpacity, 2),
      "tail_fraction = " + fmtFloat(tailFraction, 2),
      "tail_falloff = " + fmtFloat(tailFalloff, 2),
      "head_length = " + fmtFloat(headLength, 1),
      "segments = " + segments
    ]
    if (customColor || customSecondaryColor || customHeadColor) {
      out.push("")
      out.push("# Custom Color Overrides")
      if (customColor) out.push("color = " + customColor)
      if (customSecondaryColor) out.push("secondary_color = " + customSecondaryColor)
      if (customHeadColor) out.push("head_color = " + customHeadColor)
    }
    return out.join("\n") + "\n"
  }

  function pushLiveHyprland() {
    var lua = buildHyprlandLua()
    if (hyprProc.running) {
      _pendingLua = lua
      return
    }
    hyprProc.command = ["hyprctl", "eval", lua]
    hyprProc.running = true
  }

  function saveConfig() {
    pushLiveHyprland()
    var text = buildConfigText()
    if (saveProc.running) {
      _pendingSaveText = text
      return
    }
    _suppressFileReload = true
    suppressTimer.restart()
    saveProc.command = [
      "bash", "-c",
      'mkdir -p "$(dirname "$1")" && tmp="${1}.tmp.$$" && printf "%s" "$2" > "$tmp" && mv -f "$tmp" "$1"',
      "bash",
      _confPath,
      text
    ]
    saveProc.running = true
  }

  function toggleSpark() {
    if (sparkOpacity > 0.01) {
      savedOpacity = sparkOpacity
      sparkOpacity = 0.0
    } else {
      sparkOpacity = savedOpacity > 0.01 ? savedOpacity : 1.0
    }
    saveConfig()
  }

  function applyMotionPreset(preset) {
    lapSeconds = preset.lap
    glowRadius = preset.glowRadius
    glowIntensity = preset.glowIntensity
    tailFraction = preset.tailFraction
    sparkCount = preset.sparkCount
    if (sparkOpacity <= 0.01) {
      sparkOpacity = savedOpacity > 0.01 ? savedOpacity : 1.0
    }
    saveConfig()
  }

  function resetToDefaults() {
    loadDefaults()
    saveConfig()
  }

  // ------------------------------------------------------------------ I/O
  FileView {
    id: themeNameFile
    path: root._themePath
    watchChanges: true
    printErrors: false
    onLoaded: root.activeThemeName = String(text() || "").trim()
    onFileChanged: reload()
    onLoadFailed: root.activeThemeName = ""
  }

  FileView {
    id: configFile
    path: root._confPath
    watchChanges: true
    printErrors: false
    onLoaded: {
      if (root._suppressFileReload) return
      root.parseConfigText(text())
    }
    onFileChanged: {
      if (!root._suppressFileReload) reload()
    }
    onLoadFailed: {
      // Keep compiled defaults
    }
  }

  Timer {
    id: suppressTimer
    interval: 400
    onTriggered: root._suppressFileReload = false
  }

  Process {
    id: hyprProc
    onExited: {
      if (root._pendingLua !== "") {
        var next = root._pendingLua
        root._pendingLua = ""
        hyprProc.command = ["hyprctl", "eval", next]
        hyprProc.running = true
      }
    }
  }

  Process {
    id: saveProc
    onExited: {
      if (root._pendingSaveText !== "") {
        var next = root._pendingSaveText
        root._pendingSaveText = ""
        root._suppressFileReload = true
        suppressTimer.restart()
        saveProc.command = [
          "bash", "-c",
          'mkdir -p "$(dirname "$1")" && tmp="${1}.tmp.$$" && printf "%s" "$2" > "$tmp" && mv -f "$tmp" "$1"',
          "bash",
          root._confPath,
          next
        ]
        saveProc.running = true
      }
    }
  }

  Process {
    id: applyProc
    onExited: {
      if (root._pendingApplyHex !== "") {
        var next = root._pendingApplyHex
        root._pendingApplyHex = ""
        root.dispatchThemeApply(next)
      }
    }
  }

  // ------------------------------------------------------------------ bar button
  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    active: root.opened
    tooltipText: root.sparkEnabled
      ? ("Gridline Control Center (" + root.variantLabel + ") · Right-click to mute Spark")
      : ("Gridline Control Center (Spark Muted) · Right-click to enable")
    iconComponent: Component {
      SparkIcon {
        iconSize: button.visualIconSize
        frameColor: root.barForeground
        accentColor: root.currentColor
        sparkActive: root.sparkEnabled
      }
    }
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.RightButton) root.toggleSpark()
      else if (buttonCode === Qt.LeftButton) root.toggle()
    }
  }

  // ------------------------------------------------------------------ popover
  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(390))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight, Style.space(540))

    content: PanelKeyCatcher {
      id: keyCatcher
      implicitHeight: mainCol.implicitHeight
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) {
        root.activeTab = (root.activeTab + direction + 4) % 4
      }

      Column {
        id: mainCol
        width: parent.width
        spacing: Style.space(10)

        // ---- Header ----
        Item {
          width: parent.width
          implicitHeight: Math.max(headerLeft.implicitHeight, headerRight.implicitHeight)

          Row {
            id: headerLeft
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(8)

            SparkIcon {
              anchors.verticalCenter: parent.verticalCenter
              iconSize: Style.space(18)
              frameColor: Commons.Color.popups.text
              accentColor: root.currentColor
              sparkActive: root.sparkEnabled
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "Gridline Control Center"
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.subtitle
              font.bold: true
              color: Commons.Color.popups.text
            }
          }

          Row {
            id: headerRight
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(6)

            Button {
              anchors.verticalCenter: parent.verticalCenter
              text: "Reset"
              tooltipText: "Restore default Spark tuning"
              bordered: true
              fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
              fontSize: Style.font.caption
              horizontalPadding: Style.space(7)
              verticalPadding: Style.space(3)
              foreground: Commons.Color.popups.text
              accent: root.currentColor
              onClicked: root.resetToDefaults()
            }

            ToggleSwitch {
              anchors.verticalCenter: parent.verticalCenter
              checked: root.sparkEnabled
              trackHeight: Style.space(18)
              cursorPad: Style.space(3)
              foreground: Commons.Color.popups.text
              accent: root.currentColor
              onToggled: root.toggleSpark()
            }
          }
        }

        // ---- 4-Tab Bar ----
        Row {
          id: tabRow
          width: parent.width
          spacing: Style.space(5)

          Repeater {
            model: ["Color", "Motion", "Glow", "Comet"]
            delegate: Button {
              required property string modelData
              required property int index
              width: (tabRow.width - tabRow.spacing * 3) / 4
              text: modelData
              selected: root.activeTab === index
              bordered: true
              fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
              fontSize: Style.font.bodySmall
              horizontalPadding: Style.space(4)
              verticalPadding: Style.space(5)
              foreground: Commons.Color.popups.text
              accent: root.currentColor
              onClicked: root.activeTab = index
            }
          }
        }

        PanelSeparator {
          width: parent.width
          foreground: Commons.Color.popups.text
        }

        // ================================================================
        // Tab 0: Color & Palette
        // ================================================================
        Column {
          visible: root.activeTab === 0
          width: parent.width
          spacing: Style.space(10)

          // Presets Row
          Item {
            width: parent.width
            implicitHeight: presetLabel.implicitHeight + presetRow.implicitHeight + Style.space(4)

            Text {
              id: presetLabel
              anchors.top: parent.top
              anchors.left: parent.left
              textFormat: Text.PlainText
              text: "Presets"
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.bodySmall
              color: Commons.Color.popups.text
              opacity: 0.88
            }

            Row {
              id: presetRow
              anchors.top: presetLabel.bottom
              anchors.topMargin: Style.space(4)
              anchors.left: parent.left
              anchors.right: parent.right
              spacing: Style.space(4)

              Repeater {
                model: root.colorPresets
                delegate: Button {
                  required property var modelData
                  width: (presetRow.width - presetRow.spacing * 4) / 5
                  text: modelData.short
                  bordered: true
                  selected: root.currentColor.toLowerCase() === modelData.hex.toLowerCase()
                  fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
                  fontSize: Style.font.caption
                  horizontalPadding: Style.space(2)
                  verticalPadding: Style.space(4)
                  foreground: Commons.Color.popups.text
                  accent: modelData.hex
                  onClicked: root.applyColorPreset(modelData)
                }
              }
            }
          }

          PanelSeparator {
            width: parent.width
            foreground: Commons.Color.popups.text
          }

          // Real-time Spectrum Slider
          SpectrumSlider {
            bar: root.bar
            label: "Hue Spectrum"
            hue: root.currentHue
            activeColor: root.currentColor
            onHueEdited: function(h) {
              root.setLiveHue(h)
            }
            onHueCommitted: function(h) {
              root.setLiveHue(h)
              root.commitColor(root.currentColor)
            }
          }

          PanelSeparator {
            width: parent.width
            foreground: Commons.Color.popups.text
          }

          // Custom Hex Input Row
          Item {
            width: parent.width
            implicitHeight: Math.max(hexLabel.implicitHeight, hexInputRow.implicitHeight)

            Text {
              id: hexLabel
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "Custom Hex"
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.bodySmall
              color: Commons.Color.popups.text
              opacity: 0.88
            }

            Row {
              id: hexInputRow
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(6)

              Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: Style.space(22)
                height: Style.space(22)
                radius: Style.space(11)
                color: root.currentColor
                border.width: 1
                border.color: "#ffffff"
              }

              TextField {
                id: hexField
                anchors.verticalCenter: parent.verticalCenter
                width: Style.space(90)
                text: root.currentColor.toUpperCase()
                font.family: root.bar ? root.bar.fontFamily : Style.font.family
                font.pixelSize: Style.font.bodySmall
                horizontalPadding: Style.space(6)
                verticalPadding: Style.space(3)
                foreground: Commons.Color.popups.text
                accent: root.currentColor

                function submitHex() {
                  var cleaned = String(text || "").trim()
                  if (/^#?[0-9a-fA-F]{6}$/.test(cleaned)) {
                    var normalized = (cleaned.startsWith("#") ? cleaned : ("#" + cleaned)).toLowerCase()
                    if (normalized !== root.currentColor.toLowerCase()) {
                      root.commitColor(normalized)
                    }
                    text = normalized.toUpperCase()
                  } else {
                    text = root.currentColor.toUpperCase()
                  }
                }

                Connections {
                  target: root
                  function onCurrentColorChanged() {
                    if (!hexField.activeFocus) {
                      hexField.text = root.currentColor.toUpperCase()
                    }
                  }
                }

                onAccepted: {
                  submitHex()
                  focus = false
                }

                onEditingFinished: submitHex()
              }
            }
          }
        }

        // ================================================================
        // Tab 1: Motion
        // ================================================================
        Column {
          visible: root.activeTab === 1
          width: parent.width
          spacing: Style.space(9)

          // Quick Motion Presets Row
          Row {
            id: motionPresetRow
            width: parent.width
            spacing: Style.space(6)

            Repeater {
              model: root.motionPresets
              delegate: Button {
                required property var modelData
                width: (motionPresetRow.width - motionPresetRow.spacing * 3) / 4
                text: modelData.label
                bordered: true
                selected: root.sparkEnabled && root.motionPresetMatches(modelData)
                fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
                fontSize: Style.font.bodySmall
                horizontalPadding: Style.space(4)
                verticalPadding: Style.space(4)
                foreground: Commons.Color.popups.text
                accent: root.currentColor
                onClicked: root.applyMotionPreset(modelData)
              }
            }
          }

          PanelSeparator {
            width: parent.width
            foreground: Commons.Color.popups.text
          }

          SliderRow {
            bar: root.bar
            accentColor: root.currentColor
            label: "Speed"
            valueText: root.lapSeconds.toFixed(1) + "s / lap"
            value: root.lapSeconds
            minimum: 1.0
            maximum: 30.0
            step: 0.5
            onValueEdited: function(v) { root.lapSeconds = v; root.pushLiveHyprland() }
            onValueCommitted: function(v) { root.lapSeconds = v; root.saveConfig() }
          }

          // Runners (1 | 2 | 3 | 4)
          Item {
            width: parent.width
            implicitHeight: Math.max(runnersLabel.implicitHeight, runnersRow.implicitHeight)

            Text {
              id: runnersLabel
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "Runners"
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.bodySmall
              color: Commons.Color.popups.text
              opacity: 0.88
            }

            Row {
              id: runnersRow
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(4)

              Repeater {
                model: [1, 2, 3, 4]
                delegate: Button {
                  required property int modelData
                  text: String(modelData)
                  bordered: true
                  selected: root.sparkCount === modelData
                  fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
                  fontSize: Style.font.bodySmall
                  horizontalPadding: Style.space(9)
                  verticalPadding: Style.space(3)
                  foreground: Commons.Color.popups.text
                  accent: root.currentColor
                  onClicked: { root.sparkCount = modelData; root.saveConfig() }
                }
              }
            }
          }

          // Direction (↻ CW | ↺ CCW)
          Item {
            width: parent.width
            implicitHeight: Math.max(dirLabel.implicitHeight, dirRow.implicitHeight)

            Text {
              id: dirLabel
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "Direction"
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.bodySmall
              color: Commons.Color.popups.text
              opacity: 0.88
            }

            Row {
              id: dirRow
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(4)

              Button {
                text: "↻ CW"
                bordered: true
                selected: root.direction >= 0
                fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
                fontSize: Style.font.bodySmall
                horizontalPadding: Style.space(9)
                verticalPadding: Style.space(3)
                foreground: Commons.Color.popups.text
                accent: root.currentColor
                onClicked: { root.direction = 1; root.saveConfig() }
              }

              Button {
                text: "↺ CCW"
                bordered: true
                selected: root.direction < 0
                fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
                fontSize: Style.font.bodySmall
                horizontalPadding: Style.space(9)
                verticalPadding: Style.space(3)
                foreground: Commons.Color.popups.text
                accent: root.currentColor
                onClicked: { root.direction = -1; root.saveConfig() }
              }
            }
          }

          // FPS (30 | 60 | 120)
          Item {
            width: parent.width
            implicitHeight: Math.max(fpsLabel.implicitHeight, fpsRow.implicitHeight)

            Text {
              id: fpsLabel
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "FPS"
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.bodySmall
              color: Commons.Color.popups.text
              opacity: 0.88
            }

            Row {
              id: fpsRow
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(4)

              Repeater {
                model: [30, 60, 120]
                delegate: Button {
                  required property int modelData
                  text: String(modelData)
                  bordered: true
                  selected: root.fps === modelData
                  fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
                  fontSize: Style.font.bodySmall
                  horizontalPadding: Style.space(9)
                  verticalPadding: Style.space(3)
                  foreground: Commons.Color.popups.text
                  accent: root.currentColor
                  onClicked: { root.fps = modelData; root.saveConfig() }
                }
              }
            }
          }

          PanelSeparator {
            width: parent.width
            foreground: Commons.Color.popups.text
          }

          // Active window only
          Item {
            width: parent.width
            implicitHeight: Math.max(activeOnlyLabel.implicitHeight, activeOnlySwitch.implicitHeight)

            Text {
              id: activeOnlyLabel
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "Active window only"
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.bodySmall
              color: Commons.Color.popups.text
              opacity: 0.88
            }

            ToggleSwitch {
              id: activeOnlySwitch
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              checked: root.activeOnly
              trackHeight: Style.space(18)
              cursorPad: Style.space(3)
              foreground: Commons.Color.popups.text
              accent: root.currentColor
              onToggled: { root.activeOnly = !root.activeOnly; root.saveConfig() }
            }
          }

          SliderRow {
            visible: !root.activeOnly
            bar: root.bar
            accentColor: root.currentColor
            label: "Inactive opacity"
            valueText: Math.round(root.inactiveOpacity * 100) + "%"
            value: root.inactiveOpacity
            minimum: 0.0
            maximum: 1.0
            step: 0.05
            onValueEdited: function(v) { root.inactiveOpacity = v; root.pushLiveHyprland() }
            onValueCommitted: function(v) { root.inactiveOpacity = v; root.saveConfig() }
          }

          // Hide in fullscreen
          Item {
            width: parent.width
            implicitHeight: Math.max(fullscreenLabel.implicitHeight, fullscreenSwitch.implicitHeight)

            Text {
              id: fullscreenLabel
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "Hide in fullscreen"
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.bodySmall
              color: Commons.Color.popups.text
              opacity: 0.88
            }

            ToggleSwitch {
              id: fullscreenSwitch
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              checked: root.hideFullscreen
              trackHeight: Style.space(18)
              cursorPad: Style.space(3)
              foreground: Commons.Color.popups.text
              accent: root.currentColor
              onToggled: { root.hideFullscreen = !root.hideFullscreen; root.saveConfig() }
            }
          }
        }

        // ================================================================
        // Tab 2: Glow
        // ================================================================
        Column {
          visible: root.activeTab === 2
          width: parent.width
          spacing: Style.space(9)

          Item {
            width: parent.width
            implicitHeight: Math.max(bloomLabel.implicitHeight, bloomSwitch.implicitHeight)

            Text {
              id: bloomLabel
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "Outer bloom"
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.bodySmall
              color: Commons.Color.popups.text
              opacity: 0.88
            }

            ToggleSwitch {
              id: bloomSwitch
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              checked: root.glowEnabled
              trackHeight: Style.space(18)
              cursorPad: Style.space(3)
              foreground: Commons.Color.popups.text
              accent: root.currentColor
              onToggled: { root.glowEnabled = !root.glowEnabled; root.saveConfig() }
            }
          }

          Column {
            width: parent.width
            spacing: Style.space(9)
            enabled: root.glowEnabled
            opacity: root.glowEnabled ? 1.0 : 0.42

            SliderRow {
              bar: root.bar
              accentColor: root.currentColor
              label: "Glow drop"
              valueText: Math.round(root.glowRadius) + " px"
              value: root.glowRadius
              minimum: 0.0
              maximum: 24.0
              step: 1.0
              integer: true
              onValueEdited: function(v) { root.glowRadius = v; root.pushLiveHyprland() }
              onValueCommitted: function(v) { root.glowRadius = v; root.saveConfig() }
            }

            SliderRow {
              bar: root.bar
              accentColor: root.currentColor
              label: "Glow intensity"
              valueText: Math.round(root.glowIntensity * 100) + "%"
              value: root.glowIntensity
              minimum: 0.0
              maximum: 1.0
              step: 0.05
              onValueEdited: function(v) { root.glowIntensity = v; root.pushLiveHyprland() }
              onValueCommitted: function(v) { root.glowIntensity = v; root.saveConfig() }
            }

            SliderRow {
              bar: root.bar
              accentColor: root.currentColor
              label: "Glow span"
              valueText: Math.round(root.glowLength * 100) + "%"
              value: root.glowLength
              minimum: 0.02
              maximum: 0.50
              step: 0.02
              onValueEdited: function(v) { root.glowLength = v; root.pushLiveHyprland() }
              onValueCommitted: function(v) { root.glowLength = v; root.saveConfig() }
            }

            // Bloom layers (1..6)
            Item {
              width: parent.width
              implicitHeight: Math.max(layersLabel.implicitHeight, layersRow.implicitHeight)

              Text {
                id: layersLabel
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: "Bloom layers"
                font.family: root.bar ? root.bar.fontFamily : Style.font.family
                font.pixelSize: Style.font.bodySmall
                color: Commons.Color.popups.text
                opacity: 0.88
              }

              Row {
                id: layersRow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(4)

                Repeater {
                  model: [1, 2, 3, 4, 5, 6]
                  delegate: Button {
                    required property int modelData
                    text: String(modelData)
                    bordered: true
                    selected: root.glowLayers === modelData
                    fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
                    fontSize: Style.font.bodySmall
                    horizontalPadding: Style.space(7)
                    verticalPadding: Style.space(3)
                    foreground: Commons.Color.popups.text
                    accent: root.currentColor
                    onClicked: { root.glowLayers = modelData; root.saveConfig() }
                  }
                }
              }
            }
          }
        }

        // ================================================================
        // Tab 3: Comet
        // ================================================================
        Column {
          visible: root.activeTab === 3
          width: parent.width
          spacing: Style.space(9)

          SliderRow {
            bar: root.bar
            accentColor: root.currentColor
            label: "Brightness"
            valueText: Math.round(root.sparkOpacity * 100) + "%"
            value: root.sparkOpacity
            minimum: 0.0
            maximum: 1.0
            step: 0.05
            onValueEdited: function(v) {
              root.sparkOpacity = v
              if (v > 0.01) root.savedOpacity = v
              root.pushLiveHyprland()
            }
            onValueCommitted: function(v) {
              root.sparkOpacity = v
              if (v > 0.01) root.savedOpacity = v
              root.saveConfig()
            }
          }

          SliderRow {
            bar: root.bar
            accentColor: root.currentColor
            label: "Tail length"
            valueText: Math.round(root.tailFraction * 100) + "%"
            value: root.tailFraction
            minimum: 0.02
            maximum: 0.85
            step: 0.02
            onValueEdited: function(v) { root.tailFraction = v; root.pushLiveHyprland() }
            onValueCommitted: function(v) { root.tailFraction = v; root.saveConfig() }
          }

          SliderRow {
            bar: root.bar
            accentColor: root.currentColor
            label: "Tail drop-off"
            valueText: root.tailFalloff.toFixed(2)
            value: root.tailFalloff
            minimum: 0.50
            maximum: 5.00
            step: 0.05
            onValueEdited: function(v) { root.tailFalloff = v; root.pushLiveHyprland() }
            onValueCommitted: function(v) { root.tailFalloff = v; root.saveConfig() }
          }

          SliderRow {
            bar: root.bar
            accentColor: root.currentColor
            label: "Head size"
            valueText: Math.round(root.headLength) + " px"
            value: root.headLength
            minimum: 2.0
            maximum: 40.0
            step: 1.0
            integer: true
            onValueEdited: function(v) { root.headLength = v; root.pushLiveHyprland() }
            onValueCommitted: function(v) { root.headLength = v; root.saveConfig() }
          }

          SliderRow {
            bar: root.bar
            accentColor: root.currentColor
            label: "Smoothness"
            valueText: root.segments + " seg"
            value: root.segments
            minimum: 16
            maximum: 96
            step: 4
            integer: true
            onValueEdited: function(v) { root.segments = Math.round(v); root.pushLiveHyprland() }
            onValueCommitted: function(v) { root.segments = Math.round(v); root.saveConfig() }
          }
        }
      }
    }
  }
}
