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
      # Strip inline comments and trim leading/trailing whitespace
      line="${line%%#*}"
      line="${line#"${line%%[![:space:]]*}"}"
      line="${line%"${line##*[![:space:]]}"}"
      [[ -z "$line" || "$line" != *=* ]] && continue

      key="${line%%=*}"
      val="${line#*=}"
      key="${key#"${key%%[![:space:]]*}"}"
      key="${key%"${key##*[![:space:]]}"}"
      val="${val#"${val%%[![:space:]]*}"}"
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

case "$THEME_NAME" in
  gridline)
    load_and_apply_palette "0x00e5ff" "0x0055aa" "0xf2faff"
    ;;
  gridline-crimson)
    load_and_apply_palette "0xff2e4c" "0x8a1024" "0xfff5f7"
    ;;
  gridline-solar)
    load_and_apply_palette "0xff9e22" "0x8f4700" "0xfffaf0"
    ;;
  *)
    if is_loaded; then
      unload_all_spark
    fi
    ;;
esac
