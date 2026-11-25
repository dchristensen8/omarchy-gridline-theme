-- Gridline Crimson compositor styling for Omarchy 4 / Hyprland

local active_border_color = "rgba(4d1828ee)"
local inactive_border_color = "rgba(421c28aa)"
local active_shadow_color = "rgba(ff2e4c40)"
local inactive_shadow_color = "rgba(040204cc)"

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
      text_color = "rgb(fff5f7)",
      text_color_inactive = "rgba(d4a6b2bb)",
      col = {
        active = "rgba(ff2e4c30)",
        inactive = "rgba(160e14aa)",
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
hl.curve("gridLinear", { type = "bezier", points = { { 0.0, 0.0 }, { 1.0, 1.0 } } })

hl.animation({ leaf = "border", enabled = true, speed = 4, bezier = "gridSnap" })
hl.animation({ leaf = "borderangle", enabled = false })
hl.animation({ leaf = "windows", enabled = true, speed = 3.5, bezier = "gridSnap" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 3.5, bezier = "gridSnap", style = "popin 92%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2.0, bezier = "gridSnap", style = "popin 92%" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 3.0, bezier = "gridSnap", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 1.8, bezier = "gridSnap", style = "fade" })
