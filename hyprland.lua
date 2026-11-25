-- Gridline compositor styling for Omarchy 4 / Hyprland

local active_border_color = "rgba(163854ee)"
local inactive_border_color = "rgba(1b364caa)"
local active_shadow_color = "rgba(00e5ff40)"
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
      text_color = "rgb(f2faff)",
      text_color_inactive = "rgba(9ac2d6bb)",
      col = {
        active = "rgba(00e5ff30)",
        inactive = "rgba(0e1824aa)",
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
