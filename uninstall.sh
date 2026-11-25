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
CURRENT_THEME_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/current/theme.name"

# 1. Unload plugin if currently loaded in Hyprland
if command -v hyprctl >/dev/null 2>&1; then
  if hyprctl plugin list 2>/dev/null | grep -q "Plugin gridline-spark"; then
    echo "Unloading gridline-spark plugin..."
    hyprctl plugin unload "$PLUGIN_SO" >/dev/null 2>&1 || true
    hyprctl plugin unload "$SCRIPT_DIR/plugin/gridline-spark.so" >/dev/null 2>&1 || true
  fi
fi

# 2. Remove installed plugin binary and empty parent directory
if [[ -f "$PLUGIN_SO" ]]; then
  echo "Removing $PLUGIN_SO ..."
  rm -f "$PLUGIN_SO"
fi
if [[ -d "$PLUGIN_LIBDIR" ]]; then
  rmdir "$PLUGIN_LIBDIR" 2>/dev/null || true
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

# 5. Warn if a Gridline theme is currently active
if [[ -f "$CURRENT_THEME_FILE" ]]; then
  current_theme="$(tr -d '[:space:]' < "$CURRENT_THEME_FILE")"
  case "$current_theme" in
    gridline|gridline-crimson|gridline-solar)
      echo "Warning: '$current_theme' is currently the active Omarchy theme." >&2
      echo "  Switch to another theme with: omarchy theme set <theme-name>" >&2
      ;;
  esac
fi

# 6. Remove installed Gridline themes
for theme in gridline gridline-crimson gridline-solar; do
  target="$THEMES_DIR/$theme"
  if [[ -e "$target" || -L "$target" ]]; then
    echo "Removing theme $target ..."
    rm -rf "$target"
  fi
done

# 7. Leave user configuration untouched
if [[ -f "$USER_CONF" ]]; then
  echo "Note: User override file left untouched at $USER_CONF"
fi

echo "Gridline uninstalled."
