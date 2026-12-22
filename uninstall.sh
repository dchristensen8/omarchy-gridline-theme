#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
THEMES_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/themes"
HOOKS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/hooks"
BAR_PLUGINS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins"
BAR_PLUGIN_ID="gridline.spark"
BAR_PLUGIN_DST="$BAR_PLUGINS_DIR/$BAR_PLUGIN_ID"
PLUGIN_LIBDIR="$HOME/.local/lib/gridline"
PLUGIN_SO="$PLUGIN_LIBDIR/gridline-spark.so"
USER_CONF="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/gridline-spark.conf"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy"
CURRENT_THEME_FILE="$STATE_DIR/current/theme.name"
LOADED_PATH_FILE="$STATE_DIR/gridline-spark.loaded-path"
WALLPAPER_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/omarchy/gridline"

# 1. Unload plugin if currently loaded in Hyprland (handles both v2 and legacy v1 paths)
if command -v hyprctl >/dev/null 2>&1; then
  if hyprctl plugin list 2>/dev/null | grep -q "Plugin gridline-spark"; then
    echo "Unloading gridline-spark plugin..."
    candidates=("$PLUGIN_SO" "$SCRIPT_DIR/plugin/gridline-spark.so")
    if [[ -f "$LOADED_PATH_FILE" ]]; then
      prev_path="$(<"$LOADED_PATH_FILE")"
      [[ -n "$prev_path" ]] && candidates+=("$prev_path")
    fi
    hypr_pid="$(pgrep -x Hyprland 2>/dev/null | head -n 1 || true)"
    if [[ -n "$hypr_pid" && -r "/proc/${hypr_pid}/maps" ]]; then
      while IFS= read -r mapped_path; do
        [[ -n "$mapped_path" ]] && candidates+=("$mapped_path")
      done < <(awk '/gridline-spark\.so$/ { print $6 }' "/proc/${hypr_pid}/maps" | sort -u)
    fi
    for p in "${candidates[@]}"; do
      hyprctl plugin list 2>/dev/null | grep -q "Plugin gridline-spark" || break
      [[ -n "$p" ]] && hyprctl plugin unload "$p" >/dev/null 2>&1 || true
    done
  fi
fi

# 2. Remove installed plugin binary, state marker, and empty parent directory
if [[ -f "$PLUGIN_SO" ]]; then
  echo "Removing $PLUGIN_SO ..."
  rm -f "$PLUGIN_SO"
fi
if [[ -d "$PLUGIN_LIBDIR" ]]; then
  rmdir "$PLUGIN_LIBDIR" 2>/dev/null || true
fi
if [[ -f "$LOADED_PATH_FILE" ]]; then
  rm -f "$LOADED_PATH_FILE"
fi

# 3. Remove Omarchy hooks
for hook in \
  "$HOOKS_DIR/theme-set.d/gridline-spark-hook.sh" \
  "$HOOKS_DIR/post-boot.d/gridline-spark-boot.sh"; do
  if [[ -e "$hook" || -L "$hook" ]]; then
    echo "Removing hook $hook ..."
    rm -f "$hook"
  fi
done

# 4. Disable and remove Quickshell bar plugin (gridline.spark)
if [[ -e "$BAR_PLUGIN_DST" || -L "$BAR_PLUGIN_DST" ]]; then
  echo "Removing Quickshell bar plugin ($BAR_PLUGIN_ID) ..."
  if ! (command -v omarchy >/dev/null 2>&1 && omarchy plugin remove "$BAR_PLUGIN_ID" --yes); then
    rm -rf "$BAR_PLUGIN_DST"
    if command -v omarchy-shell >/dev/null 2>&1; then
      omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
    fi
  fi
fi

# 5. Warn if Gridline is currently active
if [[ -f "$CURRENT_THEME_FILE" ]]; then
  current_theme="$(tr -d '[:space:]' < "$CURRENT_THEME_FILE")"
  case "$current_theme" in
    gridline|gridline-crimson|gridline-solar)
      echo "Warning: '$current_theme' is currently the active Omarchy theme." >&2
      echo "  Switch to another theme with: omarchy theme set <theme-name>" >&2
      ;;
  esac
fi

# 6. Remove installed Gridline v2 theme (including backgrounds-master/ and tools/) and any legacy v1 variants
for theme in gridline gridline-crimson gridline-solar; do
  target="$THEMES_DIR/$theme"
  if [[ -e "$target" || -L "$target" ]]; then
    echo "Removing theme $target ..."
    rm -rf "$target"
  fi
done

# 7. Clean up wallpaper cache
if [[ -d "$WALLPAPER_CACHE" ]]; then
  echo "Cleaning wallpaper cache $WALLPAPER_CACHE ..."
  rm -rf "$WALLPAPER_CACHE"
fi

# 8. Leave user configuration untouched
if [[ -f "$USER_CONF" ]]; then
  echo "Note: User override file left untouched at $USER_CONF"
fi

echo "Gridline v2.0 uninstalled cleanly."
