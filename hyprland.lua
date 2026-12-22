-- Gridline v2.0 compositor styling for Omarchy 4 / Hyprland
-- Dynamically loads active palette from colors.toml

local home = os.getenv("HOME") or ""
local state_home = os.getenv("XDG_STATE_HOME") or (home .. "/.local/state")
local colors_file = io.open(state_home .. "/omarchy/current/theme/colors.toml", "r")

local accent_hex = "00e5ff"
local active_border_color = { colors = { "rgba(00e5ffee)", "rgba(0062ccee)" }, angle = 45 }
local inactive_border_color = "rgba(19474daa)"
local lighter_bg_hex = "101c1e"
local bright_fg_hex = "f8fbfb"
local dark_fg_hex = "a2c9cd"

if colors_file then
  for line in colors_file:lines() do
    local accent = line:match('^%s*accent%s*=%s*"#(%x%x%x%x%x%x)"')
    if accent then
      accent_hex = accent
    end

    local c1, c2, ang = line:match('^%s*hyprland_active_border%s*=%s*"(rgba%(%x+%))%s+(rgba%(%x+%))%s+(-?%d+)deg"')
    if c1 and c2 and ang then
      active_border_color = { colors = { c1, c2 }, angle = tonumber(ang) }
    end

    local inact = line:match('^%s*hyprland_inactive_border%s*=%s*"(rgba%(%x+%))"')
    if inact then
      inactive_border_color = inact
    end

    local lbg = line:match('^%s*lighter_background%s*=%s*"#(%x%x%x%x%x%x)"')
    if lbg then
      lighter_bg_hex = lbg
    end

    local bfg = line:match('^%s*bright_foreground%s*=%s*"#(%x%x%x%x%x%x)"')
    if bfg then
      bright_fg_hex = bfg
    end

    local dfg = line:match('^%s*dark_foreground%s*=%s*"#(%x%x%x%x%x%x)"')
    if dfg then
      dark_fg_hex = dfg
    end
  end
  colors_file:close()
end

local active_shadow_color = "rgba(" .. accent_hex .. "40)"
local inactive_shadow_color = "rgba(03060acc)"

hl.config({
  general = {
    border_size = 2,
    col = {
      active_border = active_border_color,
      inactive_border = inactive_border_color,
    },
  },

  group = {
    col = {
      border_active = active_border_color,
      border_inactive = inactive_border_color,
    },

    groupbar = {
      text_color = "rgb(" .. bright_fg_hex .. ")",
      text_color_inactive = "rgba(" .. dark_fg_hex .. "bb)",
      col = {
        active = "rgba(" .. accent_hex .. "30)",
        inactive = "rgba(" .. lighter_bg_hex .. "aa)",
      },
    },
  },

  decoration = {
    rounding = 2,
    dim_inactive = true,
    dim_strength = 0.06,

    shadow = {
      enabled = true,
      range = 14,
      render_power = 3,
      color = active_shadow_color,
      color_inactive = inactive_shadow_color,
    },

    blur = {
      enabled = true,
      size = 6,
      passes = 2,
      vibrancy = 0.16,
    },
  },
})

-- Precision vector motion: fast launch, crisp grid lock-in, zero elastic bounce
hl.curve("gridSnap", { type = "bezier", points = { { 0.12, 0.9 }, { 0.2, 1.0 } } })

hl.animation({ leaf = "border", enabled = true, speed = 4, bezier = "gridSnap" })
hl.animation({ leaf = "borderangle", enabled = false })
hl.animation({ leaf = "windows", enabled = true, speed = 3.5, bezier = "gridSnap" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 3.5, bezier = "gridSnap", style = "popin 92%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2.0, bezier = "gridSnap", style = "popin 92%" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 3.0, bezier = "gridSnap", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 1.8, bezier = "gridSnap", style = "fade" })
