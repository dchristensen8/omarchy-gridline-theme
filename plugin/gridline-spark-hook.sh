#!/usr/bin/env bash
# Omarchy theme-set hook for the gridline-spark Hyprland plugin.
# Install with:
#   omarchy hook install theme-set /path/to/plugin/gridline-spark-hook.sh
set -u

THEME_NAME="${1:-}"
PLUGIN_PATH="${GRIDLINE_SPARK_SO:-$HOME/.local/lib/gridline/gridline-spark.so}"
STATE_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/gridline-spark.loaded-path"
USER_CONF="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/gridline-spark.conf"
LOOKNFEEL_LUA="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/looknfeel.lua"
CURRENT_THEME_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/current/theme"

command -v hyprctl >/dev/null 2>&1 || exit 0

is_loaded() {
  hyprctl plugin list 2>/dev/null | grep -q "Plugin gridline-spark"
}

unload_all_spark() {
  local candidates=()
  candidates+=("$PLUGIN_PATH")

  if [[ -f "$STATE_FILE" ]]; then
    local prev_path=""
    prev_path="$(<"$STATE_FILE")"
    [[ -n "$prev_path" ]] && candidates+=("$prev_path")
  fi

  local hypr_pid=""
  hypr_pid="$(pgrep -x Hyprland 2>/dev/null | head -n 1 || true)"
  if [[ -n "$hypr_pid" && -r "/proc/${hypr_pid}/maps" ]]; then
    local mapped_path=""
    while IFS= read -r mapped_path; do
      [[ -n "$mapped_path" ]] && candidates+=("$mapped_path")
    done < <(awk '/gridline-spark\.so$/ { print $6 }' "/proc/${hypr_pid}/maps" | sort -u)
  fi

  local p=""
  for p in "${candidates[@]}"; do
    is_loaded || break
    [[ -n "$p" ]] && hyprctl plugin unload "$p" >/dev/null 2>&1 || true
  done

  rm -f "$STATE_FILE"
}

apply_user_overrides() {
  # 1. Re-evaluate ~/.config/hypr/looknfeel.lua if it configures gridline_spark
  if [[ -f "$LOOKNFEEL_LUA" ]] && grep -q "gridline_spark" "$LOOKNFEEL_LUA" 2>/dev/null; then
    hyprctl eval "dofile([==[${LOOKNFEEL_LUA}]==])" >/dev/null 2>&1 || true
  fi

  # 2. Apply ~/.config/omarchy/gridline-spark.conf last (highest priority)
  if [[ -f "$USER_CONF" ]]; then
    local line="" key="" val=""
    while IFS= read -r line || [[ -n "$line" ]]; do
      # Skip full-line comments and blank lines; strip inline comments only after whitespace
      # so manual '#RRGGBB' color values after '=' are preserved.
      line="${line#"${line%%[![:space:]]*}"}"
      line="${line%"${line##*[![:space:]]}"}"
      [[ -z "$line" || "$line" == \#* || "$line" != *=* ]] && continue

      key="${line%%=*}"
      val="${line#*=}"
      key="${key#"${key%%[![:space:]]*}"}"
      key="${key%"${key##*[![:space:]]}"}"
      val="${val#"${val%%[![:space:]]*}"}"
      val="${val%%[[:space:]]#*}"
      val="${val%"${val##*[![:space:]]}"}"

      [[ -z "$key" || -z "$val" ]] && continue
      [[ "$key" =~ ^[a-z_]+$ ]] || continue

      local lua_val="$val"
      case "$key" in
        glow_enabled|active_only|hide_fullscreen)
          case "${val,,}" in
            1|true|yes|on)  lua_val="true" ;;
            0|false|no|off) lua_val="false" ;;
            *) continue ;;
          esac
          ;;
        color|secondary_color|head_color)
          [[ "$lua_val" == \#* ]] && lua_val="0x${lua_val#\#}"
          ;;
      esac

      # Allow only safe Lua literals (booleans, numbers, hex colors)
      [[ "$lua_val" =~ ^(true|false|-?[0-9]+(\.[0-9]+)?|0[xX][0-9a-fA-F]+)$ ]] || continue

      if ! hyprctl eval "hl.config({ plugin = { gridline_spark = { ${key} = ${lua_val} } } })" >/dev/null 2>&1; then
        hyprctl keyword "plugin:gridline_spark:${key}" "$val" >/dev/null 2>&1 || true
      fi
    done < "$USER_CONF"
  fi
}

load_and_apply_palette() {
  local primary="$1"
  local secondary="$2"
  local head="$3"

  [[ -f "$PLUGIN_PATH" ]] || return 0

  if ! is_loaded; then
    hyprctl plugin load "$PLUGIN_PATH" >/dev/null 2>&1 || return 0
    mkdir -p "$(dirname "$STATE_FILE")"
    printf '%s\n' "$PLUGIN_PATH" > "$STATE_FILE"
  fi

  # Set only the 3 theme palette keys so user motion/glow/behavior settings are preserved
  if ! hyprctl eval "hl.config({ plugin = { gridline_spark = { color = ${primary}, secondary_color = ${secondary}, head_color = ${head} } } })" >/dev/null 2>&1; then
    hyprctl keyword plugin:gridline_spark:color "$primary" >/dev/null 2>&1 || true
    hyprctl keyword plugin:gridline_spark:secondary_color "$secondary" >/dev/null 2>&1 || true
    hyprctl keyword plugin:gridline_spark:head_color "$head" >/dev/null 2>&1 || true
  fi

  apply_user_overrides
}

# Resolve active palette from colors.toml or gridline-spark.conf
resolve_active_colors() {
  local prim="0x00e5ff"
  local sec="0x0055aa"
  local head="0xf2faff"

  # If colors.toml exists, read semantic accent
  if [[ -f "$CURRENT_THEME_DIR/colors.toml" ]] && command -v omarchy-theme-color >/dev/null 2>&1; then
    local acc=""
    acc="$(omarchy-theme-color --file "$CURRENT_THEME_DIR/colors.toml" accent 2>/dev/null || true)"
    if [[ -n "$acc" && "$acc" =~ ^#[0-9a-fA-F]{6}$ ]]; then
      prim="0x${acc#\#}"
    fi
  fi

  # If gridline-spark.conf defines color, it overrides (supports both 0xRRGGBB and #RRGGBB)
  if [[ -f "$USER_CONF" ]]; then
    local c=""
    c="$(awk -F= '/^[[:space:]]*color[[:space:]]*=/ { v=$2; sub(/^[[:space:]]+/, "", v); sub(/[[:space:]]+#.*$/, "", v); sub(/[[:space:]]+$/, "", v); print v }' "$USER_CONF" 2>/dev/null | tail -n 1 || true)"
    if [[ "$c" =~ ^#[0-9a-fA-F]{6}$ ]]; then
      prim="0x${c#\#}"
    elif [[ "$c" =~ ^0[xX][0-9a-fA-F]{6}$ ]]; then
      prim="$c"
    fi
  fi

  load_and_apply_palette "$prim" "$sec" "$head"
}

case "$THEME_NAME" in
  gridline|gridline-crimson|gridline-solar)
    resolve_active_colors
    ;;
  *)
    if is_loaded; then
      unload_all_spark
    fi
    ;;
esac
