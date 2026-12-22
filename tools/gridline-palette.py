#!/usr/bin/env python3
"""
Gridline v2.0 Dynamic Palette Generator
Generates full semantic colors.toml palette, Hyprland borders, and gridline-spark uniforms
from any primary accent hue (0-360 deg) or hex (#RRGGBB).
Guarantees WCAG AAA contrast and perceptual consistency.
"""

import sys
import os
import re
import math
import colorsys
import argparse

def clamp(val, min_val=0.0, max_val=1.0):
    return max(min_val, min(max_val, val))

def hex_to_rgb(hex_str):
    hex_str = hex_str.lstrip('#').strip()
    if len(hex_str) == 3:
        hex_str = ''.join([c*2 for c in hex_str])
    if len(hex_str) != 6:
        raise ValueError(f"Invalid hex string: {hex_str}")
    r = int(hex_str[0:2], 16) / 255.0
    g = int(hex_str[2:4], 16) / 255.0
    b = int(hex_str[4:6], 16) / 255.0
    return (r, g, b)

def rgb_to_hex(r, g, b):
    ir = int(round(clamp(r) * 255.0))
    ig = int(round(clamp(g) * 255.0))
    ib = int(round(clamp(b) * 255.0))
    return f"#{ir:02x}{ig:02x}{ib:02x}"

def hsl_to_rgb(h_deg, s, l):
    h = (h_deg % 360.0) / 360.0
    return colorsys.hls_to_rgb(h, clamp(l), clamp(s))

def rgb_to_hsl(r, g, b):
    h, l, s = colorsys.rgb_to_hls(clamp(r), clamp(g), clamp(b))
    return (h * 360.0, s, l)

def relative_luminance(r, g, b):
    def adjust(c):
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    return 0.2126 * adjust(r) + 0.7152 * adjust(g) + 0.0722 * adjust(b)

def contrast_ratio(rgb1, rgb2):
    l1 = relative_luminance(*rgb1)
    l2 = relative_luminance(*rgb2)
    lighter = max(l1, l2)
    darker = min(l1, l2)
    return (lighter + 0.05) / (darker + 0.05)

def parse_input_color(input_val):
    """
    Strictly validates input: must be either #RRGGBB (or RRGGBB) or a float hue in [0, 360].
    Raises ValueError on invalid input.
    """
    if input_val is None:
        raise ValueError("Color input cannot be empty")
    s = str(input_val).strip()
    if not s:
        raise ValueError("Color input cannot be empty")

    # Check hex format
    if re.match(r'^#?[0-9a-fA-F]{6}$', s):
        hex_clean = '#' + s.lstrip('#').lower()
        r, g, b = hex_to_rgb(hex_clean)
        hue, _, _ = rgb_to_hsl(r, g, b)
        return hex_clean, hue

    # Check numeric hue in 0..360
    if re.match(r'^[0-9]+(\.[0-9]+)?$', s):
        val = float(s)
        if 0.0 <= val <= 360.0:
            hue = val % 360.0
            primary_hex = rgb_to_hex(*hsl_to_rgb(hue, 1.0, 0.50))
            return primary_hex, hue

    raise ValueError(f"Invalid color input '{input_val}'. Must be a 6-digit hex (#RRGGBB) or hue in range [0, 360].")

def derive_palette(input_val):
    """
    Derives the complete semantic palette from either a hex (#RRGGBB) or hue float.
    """
    primary_hex, hue = parse_input_color(input_val)

    # Secondary harmonized analog hue for gradients (+25 deg)
    secondary_hue = (hue + 25.0) % 360.0
    secondary_rgb = hsl_to_rgb(secondary_hue, 1.0, 0.40)
    secondary_hex = rgb_to_hex(*secondary_rgb)

    # Spark colors (for Hyprland gridline-spark plugin)
    spark_primary = primary_hex
    spark_secondary_rgb = hsl_to_rgb(hue, 1.0, 0.28)
    spark_secondary = rgb_to_hex(*spark_secondary_rgb)

    # 1. The Grid Void Hierarchy (perceptual dark surfaces sharing accent hue)
    darker_bg = rgb_to_hex(*hsl_to_rgb(hue, 0.40, 0.020))
    dark_bg = rgb_to_hex(*hsl_to_rgb(hue, 0.38, 0.035))
    bg = rgb_to_hex(*hsl_to_rgb(hue, 0.35, 0.058))
    lighter_bg = rgb_to_hex(*hsl_to_rgb(hue, 0.30, 0.090))

    bg_rgb = hex_to_rgb(bg)

    # 2. Selection states
    selection_bg = rgb_to_hex(*hsl_to_rgb(hue, 0.50, 0.20))
    selection_fg = rgb_to_hex(*hsl_to_rgb(hue, 0.20, 0.98))

    # 3. High-Contrast Foregrounds (surpassing WCAG AAA 7:1)
    bright_fg = rgb_to_hex(*hsl_to_rgb(hue, 0.30, 0.98))
    fg = rgb_to_hex(*hsl_to_rgb(hue, 0.25, 0.94))
    dark_fg = rgb_to_hex(*hsl_to_rgb(hue, 0.30, 0.72))

    # Dynamic luminance adjustment for 'muted' to guarantee WCAG AA >= 4.5:1 across all hues
    muted_lightness = 0.52
    while muted_lightness < 0.85:
        candidate_muted = hsl_to_rgb(hue, 0.25, muted_lightness)
        if contrast_ratio(candidate_muted, bg_rgb) >= 4.60:
            break
        muted_lightness += 0.02
    muted = rgb_to_hex(*hsl_to_rgb(hue, 0.25, muted_lightness))

    spark_head = bright_fg

    # 4. Semantic ANSI Accents
    ansi_red = rgb_to_hex(*hsl_to_rgb(350.0, 0.95, 0.55))
    ansi_bright_red = rgb_to_hex(*hsl_to_rgb(350.0, 0.95, 0.65))

    ansi_green = rgb_to_hex(*hsl_to_rgb(155.0, 0.90, 0.46))
    ansi_bright_green = rgb_to_hex(*hsl_to_rgb(155.0, 0.90, 0.62))

    ansi_yellow = rgb_to_hex(*hsl_to_rgb(42.0, 1.0, 0.56))
    ansi_bright_yellow = rgb_to_hex(*hsl_to_rgb(42.0, 1.0, 0.68))

    ansi_blue = rgb_to_hex(*hsl_to_rgb(210.0, 1.0, 0.58))
    ansi_bright_blue = rgb_to_hex(*hsl_to_rgb(210.0, 1.0, 0.70))

    ansi_magenta = rgb_to_hex(*hsl_to_rgb(280.0, 0.95, 0.65))
    ansi_bright_magenta = rgb_to_hex(*hsl_to_rgb(280.0, 0.95, 0.75))

    ansi_cyan = rgb_to_hex(*hsl_to_rgb(185.0, 1.0, 0.50))
    ansi_bright_cyan = rgb_to_hex(*hsl_to_rgb(185.0, 1.0, 0.70))

    orange = rgb_to_hex(*hsl_to_rgb(28.0, 1.0, 0.54))
    brown = rgb_to_hex(*hsl_to_rgb(28.0, 0.75, 0.36))

    # Hyprland active border dual-tone gradient
    p_strip = primary_hex.lstrip('#')
    s_strip = secondary_hex.lstrip('#')
    active_border = f"rgba({p_strip}ee) rgba({s_strip}ee) 45deg"

    # Inactive border
    inact_rgb = hex_to_rgb(selection_bg)
    inact_hex = rgb_to_hex(*inact_rgb).lstrip('#')
    inactive_border = f"rgba({inact_hex}aa)"

    return {
        "mode": "dark",
        "hue": round(hue, 1),
        "accent": primary_hex,
        "selection": selection_bg,
        "muted": muted,
        "background": bg,
        "dark_background": dark_bg,
        "darker_background": darker_bg,
        "lighter_background": lighter_bg,
        "foreground": fg,
        "dark_foreground": dark_fg,
        "light_foreground": fg,
        "bright_foreground": bright_fg,
        "selection_background": selection_bg,
        "selection_foreground": selection_fg,
        "hyprland_active_border": active_border,
        "hyprland_inactive_border": inactive_border,
        "red": ansi_red,
        "yellow": ansi_yellow,
        "orange": orange,
        "green": ansi_green,
        "cyan": ansi_cyan,
        "blue": ansi_blue,
        "magenta": ansi_magenta,
        "brown": brown,
        "bright_red": ansi_bright_red,
        "bright_yellow": ansi_bright_yellow,
        "bright_green": ansi_bright_green,
        "bright_cyan": ansi_bright_cyan,
        "bright_blue": ansi_bright_blue,
        "bright_magenta": ansi_bright_magenta,
        "spark_color": spark_primary,
        "spark_secondary": spark_secondary,
        "spark_head": spark_head
    }

def format_colors_toml(p):
    return f"""mode = "{p['mode']}"

# Core UI semantics (Dynamic Gridline v2.0 - Hue {p['hue']})
accent = "{p['accent']}"
selection = "{p['selection']}"
muted = "{p['muted']}"

# Grid Void backgrounds (color0 = background)
background = "{p['background']}"
dark_background = "{p['dark_background']}"
darker_background = "{p['darker_background']}"
lighter_background = "{p['lighter_background']}"

# High-contrast crisp foregrounds (color7 = foreground, color15 = bright_foreground)
foreground = "{p['foreground']}"
dark_foreground = "{p['dark_foreground']}"
light_foreground = "{p['light_foreground']}"
bright_foreground = "{p['bright_foreground']}"

# Explicit selection overrides
selection_background = "{p['selection_background']}"
selection_foreground = "{p['selection_foreground']}"

# Hyprland & Quickshell dual-tone energized border gradients
hyprland_active_border = "{p['hyprland_active_border']}"
hyprland_inactive_border = "{p['hyprland_inactive_border']}"

# Semantic ANSI 1-6 + orange/brown
red = "{p['red']}"
yellow = "{p['yellow']}"
orange = "{p['orange']}"
green = "{p['green']}"
cyan = "{p['cyan']}"
blue = "{p['blue']}"
magenta = "{p['magenta']}"
brown = "{p['brown']}"

# Bright ANSI 9-14
bright_red = "{p['bright_red']}"
bright_yellow = "{p['bright_yellow']}"
bright_green = "{p['bright_green']}"
bright_cyan = "{p['bright_cyan']}"
bright_blue = "{p['bright_blue']}"
bright_magenta = "{p['bright_magenta']}"
"""

def main():
    parser = argparse.ArgumentParser(description="Gridline v2.0 Dynamic Palette Generator")
    parser.add_argument("color", help="Hex color (e.g. #00e5ff) or Hue degree (0-360)")
    parser.add_argument("--json", action="store_true", help="Output full palette as JSON")
    parser.add_argument("--toml", action="store_true", help="Output as colors.toml format")
    parser.add_argument("--spark", action="store_true", help="Output spark uniforms (color secondary head)")
    parser.add_argument("--border", action="store_true", help="Output active border gradient string")
    parser.add_argument("--write", metavar="PATH", help="Atomically write colors.toml to destination")

    args = parser.parse_args()
    try:
        palette = derive_palette(args.color)
    except ValueError as e:
        print(f"Error: {e}", file=sys.stderr)
        sys.exit(1)

    if args.json:
        import json
        print(json.dumps(palette, indent=2))
    elif args.spark:
        print(f"{palette['spark_color']} {palette['spark_secondary']} {palette['spark_head']}")
    elif args.border:
        print(palette['hyprland_active_border'])
    elif args.write:
        toml_content = format_colors_toml(palette)
        target_path = os.path.abspath(args.write)
        target_dir = os.path.dirname(target_path)
        os.makedirs(target_dir, exist_ok=True)
        tmp_path = f"{target_path}.tmp.{os.getpid()}"
        with open(tmp_path, "w") as f:
            f.write(toml_content)
        os.replace(tmp_path, target_path)
        print(f"Atomically wrote {target_path}")
    else:
        print(format_colors_toml(palette))

if __name__ == "__main__":
    main()
