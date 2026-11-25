#!/usr/bin/env bash
# Omarchy post-boot hook for the gridline-spark Hyprland plugin.
# Ensures gridline-spark.so loads automatically on login when a Gridline theme is active.
set -u

THEME_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/current/theme.name"
THEME_HOOK="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/hooks/theme-set.d/gridline-spark-hook.sh"

[[ -f "$THEME_FILE" && -x "$THEME_HOOK" ]] || exit 0

THEME_NAME="$(<"$THEME_FILE")"
case "$THEME_NAME" in
  gridline*)
    "$THEME_HOOK" "$THEME_NAME"
    ;;
esac
