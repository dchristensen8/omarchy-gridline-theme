#!/usr/bin/env python3
"""
Gridline v2.0 Wallpaper Tinting & Cache Manager
Performs true HSL hue rotation on canonical master wallpapers (Cyan anchor ~186 deg).
Supports images (ImageMagick -modulate) and videos (ffmpeg hue filter)
with disk caching in ~/.cache/omarchy/gridline/wallpapers/<hex>/.
Runs detached with low priority to ensure zero stutter.
"""

import sys
import os
import re
import colorsys
import subprocess
import argparse

CACHE_BASE = os.path.join(
    os.environ.get("XDG_CACHE_HOME", os.path.expanduser("~/.cache")),
    "omarchy",
    "gridline",
    "wallpapers",
)

def clamp(val, min_val=0.0, max_val=1.0):
    return max(min_val, min(max_val, val))

def hex_to_rgb(hex_str):
    hex_str = hex_str.lstrip('#').strip()
    if len(hex_str) == 3:
        hex_str = ''.join([c * 2 for c in hex_str])
    if len(hex_str) != 6:
        raise ValueError(f"Invalid hex string: {hex_str}")
    r = int(hex_str[0:2], 16) / 255.0
    g = int(hex_str[2:4], 16) / 255.0
    b = int(hex_str[4:6], 16) / 255.0
    return (r, g, b)

def rgb_to_hsl(r, g, b):
    h, l, s = colorsys.rgb_to_hls(clamp(r), clamp(g), clamp(b))
    return (h * 360.0, s, l)

def calculate_modulate_hue(target_hue_deg):
    """
    In ImageMagick -modulate Brightness,Saturation,Hue:
    Hue=100 means 0 shift.
    Hue=0 means -180 deg shift.
    Hue=200 means +180 deg shift.
    Master images have Cyan anchor at ~186.0 deg.
    """
    delta_h = ((target_hue_deg - 186.0 + 180.0) % 360.0) - 180.0
    hue_val = 100.0 + (delta_h / 180.0) * 100.0
    return round(clamp(hue_val, 0.0, 200.0), 2)

def tint_video(src_path, dst_path, target_hue):
    hue_offset_deg = (target_hue - 186.0) % 360.0
    os.makedirs(os.path.dirname(dst_path), exist_ok=True)
    base, ext = os.path.splitext(dst_path)
    tmp_path = f"{base}.tmp.{os.getpid()}{ext or '.mp4'}"

    if subprocess.call(["which", "ffmpeg"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL) == 0:
        cmd = [
            "ffmpeg", "-y",
            "-i", src_path,
            "-vf", f"hue=h={hue_offset_deg:.1f}",
            "-c:v", "libx264",
            "-crf", "20",
            "-preset", "ultrafast",
            "-an",
            tmp_path
        ]
        try:
            subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True)
            if os.path.exists(tmp_path) and os.path.getsize(tmp_path) > 0:
                os.replace(tmp_path, dst_path)
                return True
        except Exception:
            if os.path.exists(tmp_path):
                os.remove(tmp_path)
    return False

def tint_image(src_path, dst_path, target_hue):
    modulate_val = calculate_modulate_hue(target_hue)
    os.makedirs(os.path.dirname(dst_path), exist_ok=True)
    base, ext = os.path.splitext(dst_path)
    tmp_path = f"{base}.tmp.{os.getpid()}{ext}"

    # Use ImageMagick for accurate HSL hue rotation
    if subprocess.call(["which", "magick"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL) == 0:
        cmd = [
            "magick", src_path,
            "-modulate", f"100,100,{modulate_val}",
            tmp_path
        ]
        try:
            subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True)
            if os.path.exists(tmp_path) and os.path.getsize(tmp_path) > 0:
                os.replace(tmp_path, dst_path)
                return True
        except Exception:
            if os.path.exists(tmp_path):
                os.remove(tmp_path)
    return False

def is_video(filename):
    return filename.lower().endswith(('.mp4', '.webm', '.mkv', '.avi', '.mov'))

def get_tinted_wallpaper(src_wallpaper, hex_color, async_render=False):
    clean_hex = hex_color.lstrip('#').lower()
    base_name = os.path.basename(src_wallpaper)
    cache_dir = os.path.join(CACHE_BASE, clean_hex)
    cached_file = os.path.join(cache_dir, base_name)

    if os.path.exists(cached_file) and os.path.getsize(cached_file) > 0:
        return cached_file

    r, g, b = hex_to_rgb(hex_color)
    target_hue, _, _ = rgb_to_hsl(r, g, b)

    if clean_hex == "00e5ff":
        return src_wallpaper

    if async_render:
        cmd = [
            "nice", "-n", "19",
            sys.executable, __file__,
            "--render-single", src_wallpaper, cached_file, hex_color
        ]
        subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        return src_wallpaper

    # Synchronous render
    if is_video(base_name):
        success = tint_video(src_wallpaper, cached_file, target_hue)
    else:
        success = tint_image(src_wallpaper, cached_file, target_hue)
    return cached_file if success else src_wallpaper

def main():
    parser = argparse.ArgumentParser(description="Gridline v2.0 Wallpaper Tint & Cache Manager")
    parser.add_argument("color", help="Hex color (e.g. #ff2e4c)")
    parser.add_argument("wallpaper_pos", nargs="?", default=None, help="Positional wallpaper path to tint")
    parser.add_argument("--wallpaper", dest="wallpaper_opt", help="Named wallpaper path to tint")
    parser.add_argument("--all", action="store_true", help="Pre-tint all wallpapers in backgrounds/ directory")
    parser.add_argument("--async", dest="async_mode", action="store_true", help="Render asynchronously in background")
    parser.add_argument("--render-single", nargs=3, metavar=("SRC", "DST", "HEX"), help=argparse.SUPPRESS)

    args = parser.parse_args()

    if args.render_single:
        src, dst, hex_col = args.render_single
        r, g, b = hex_to_rgb(hex_col)
        h, _, _ = rgb_to_hsl(r, g, b)
        if is_video(os.path.basename(src)):
            tint_video(src, dst, h)
        else:
            tint_image(src, dst, h)
        return

    script_dir = os.path.dirname(os.path.abspath(__file__))
    project_root = os.path.dirname(script_dir)
    master_dir = os.path.join(project_root, "backgrounds-master")
    bg_dir = master_dir if os.path.isdir(master_dir) else os.path.join(project_root, "backgrounds")

    hex_color = args.color.lstrip('#').lower()
    if not re.match(r'^[0-9a-f]{6}$', hex_color):
        print(f"Error: Invalid hex color '{args.color}'", file=sys.stderr)
        sys.exit(1)
    hex_color = '#' + hex_color

    target_wallpaper = args.wallpaper_opt or args.wallpaper_pos

    if target_wallpaper:
        result = get_tinted_wallpaper(target_wallpaper, hex_color, async_render=args.async_mode)
        print(result)
    elif args.all:
        print(f"Rendering wallpaper cache for {hex_color} in {bg_dir} ...")
        for f in sorted(os.listdir(bg_dir)):
            if f.lower().endswith(('.jpg', '.jpeg', '.png', '.webp', '.mp4', '.webm')):
                full_src = os.path.join(bg_dir, f)
                cached = get_tinted_wallpaper(full_src, hex_color, async_render=False)
                print(f"  {f} -> {cached}")
    else:
        for f in sorted(os.listdir(bg_dir)):
            if f.lower().endswith(('.jpg', '.jpeg', '.png', '.webp')):
                result = get_tinted_wallpaper(os.path.join(bg_dir, f), hex_color, async_render=args.async_mode)
                print(result)
                break

if __name__ == "__main__":
    main()
