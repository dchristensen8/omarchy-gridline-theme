#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
THEMES_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/themes"
HOOKS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/hooks"
BAR_PLUGINS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins"
BAR_PLUGIN_ID="gridline.spark"
BAR_PLUGIN_SRC="$SCRIPT_DIR/bar-plugin"
BAR_PLUGIN_DST="$BAR_PLUGINS_DIR/$BAR_PLUGIN_ID"
PLUGIN_LIBDIR="$HOME/.local/lib/gridline"
PLUGIN_SO="$PLUGIN_LIBDIR/gridline-spark.so"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy"
CURRENT_THEME_FILE="$STATE_DIR/current/theme.name"
LOADED_PATH_FILE="$STATE_DIR/gridline-spark.loaded-path"

PLUGIN_ONLY=false
LINK_MODE=false
NO_APPLY=false

usage() {
  cat <<'EOF'
Usage: ./install.sh [OPTIONS]

Install the unified Gridline v2.0 Omarchy theme, dynamic color & wallpaper tools,
build/install the gridline-spark Hyprland plugin, and install the Gridline Control
Center Quickshell bar widget (gridline.spark).

Options:
  --plugin-only   Rebuild and reinstall gridline-spark.so, hooks, and the
                  gridline.spark bar widget only (useful after a Hyprland upgrade)
  --link          Symlink theme directory for local development instead of copying
  --no-apply      Install without running 'omarchy theme set gridline'
  -h, --help      Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --plugin-only)
      PLUGIN_ONLY=true
      shift
      ;;
    --link)
      LINK_MODE=true
      shift
      ;;
    --no-apply)
      NO_APPLY=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: Unknown option '$1'" >&2
      echo >&2
      usage >&2
      exit 1
      ;;
  esac
done

check_build_deps() {
  local missing=()
  command -v g++ >/dev/null 2>&1 || missing+=("g++")
  command -v make >/dev/null 2>&1 || missing+=("make")
  command -v pkg-config >/dev/null 2>&1 || missing+=("pkg-config")

  if [[ ${#missing[@]} -gt 0 ]] || ! pkg-config --exists hyprland; then
    echo "Error: Missing required build dependencies for gridline-spark.so." >&2
    if [[ ${#missing[@]} -gt 0 ]]; then
      echo "  Missing tools: ${missing[*]}" >&2
    fi
    if command -v pkg-config >/dev/null 2>&1 && ! pkg-config --exists hyprland; then
      echo "  Missing pkg-config package: hyprland" >&2
    fi
    echo "  On Arch / Omarchy, install them with:" >&2
    echo "    sudo pacman -S base-devel hyprland" >&2
    exit 1
  fi
}

check_runtime_deps() {
  local optional_missing=()
  command -v python3 >/dev/null 2>&1 || optional_missing+=("python")
  command -v jq >/dev/null 2>&1 || optional_missing+=("jq")
  command -v magick >/dev/null 2>&1 || optional_missing+=("imagemagick")

  if [[ ${#optional_missing[@]} -gt 0 ]]; then
    echo "Warning: Optional runtime dependencies missing for dynamic color/wallpaper switching: ${optional_missing[*]}" >&2
    echo "  Install with: sudo pacman -S ${optional_missing[*]}" >&2
  fi
}

install_themes() {
  mkdir -p "$THEMES_DIR"

  # Remove legacy v1 variant theme directories if they exist
  for legacy in gridline-crimson gridline-solar; do
    if [[ -d "$THEMES_DIR/$legacy" || -L "$THEMES_DIR/$legacy" ]]; then
      echo "Removing deprecated v1 variant $THEMES_DIR/$legacy ..."
      rm -rf "$THEMES_DIR/$legacy"
    fi
  done

  if [[ "$LINK_MODE" == true ]]; then
    echo "Linking unified Gridline v2.0 theme into $THEMES_DIR/gridline ..."
    rm -rf "$THEMES_DIR/gridline"
    ln -sfn "$SCRIPT_DIR" "$THEMES_DIR/gridline"
  else
    local dst="$THEMES_DIR/gridline"
    echo "Installing unified Gridline v2.0 theme into $dst ..."
    rm -rf "$dst"
    mkdir -p "$dst/backgrounds" "$dst/backgrounds-master" "$dst/tools"

    # Install static theme configs and preview/lock assets
    local config_files=(
      colors.toml
      hyprland.lua
      btop.theme
      helix.toml
      obsidian.css
      chromium.theme
      icons.theme
      keyboard.rgb
      unlock.png
      preview.png
      preview-unlock.png
    )
    local f=""
    for f in "${config_files[@]}"; do
      if [[ -f "$SCRIPT_DIR/$f" ]]; then
        cp -a "$SCRIPT_DIR/$f" "$dst/$f"
      fi
    done

    shopt -s nullglob
    for f in "$SCRIPT_DIR"/shell.*.toml; do
      cp -a "$f" "$dst/"
    done

    # Install wallpapers and pristine master copies (never overwritten during tinting)
    for f in "$SCRIPT_DIR"/backgrounds/*; do
      [[ -f "$f" ]] || continue
      cp -a "$f" "$dst/backgrounds/"
      cp -a "$f" "$dst/backgrounds-master/"
    done

    # Install executable dynamic color & wallpaper tools (excluding __pycache__, *.pyc, .keep)
    for f in gridline-apply-color gridline-palette.py gridline-tint-wallpaper.py; do
      if [[ -f "$SCRIPT_DIR/tools/$f" ]]; then
        install -Dm755 "$SCRIPT_DIR/tools/$f" "$dst/tools/$f"
      fi
    done
    shopt -u nullglob
  fi
}

unload_plugin_if_loaded() {
  if ! command -v hyprctl >/dev/null 2>&1; then
    return 0
  fi

  if ! hyprctl plugin list 2>/dev/null | grep -q "Plugin gridline-spark"; then
    return 0
  fi

  echo "Unloading active gridline-spark plugin..."
  local candidates=("$PLUGIN_SO" "$SCRIPT_DIR/plugin/gridline-spark.so")

  if [[ -f "$LOADED_PATH_FILE" ]]; then
    local prev_path=""
    prev_path="$(<"$LOADED_PATH_FILE")"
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
    hyprctl plugin list 2>/dev/null | grep -q "Plugin gridline-spark" || break
    [[ -n "$p" ]] && hyprctl plugin unload "$p" >/dev/null 2>&1 || true
  done

  rm -f "$LOADED_PATH_FILE"
}

build_and_install_plugin() {
  check_build_deps
  unload_plugin_if_loaded

  echo "Building and installing gridline-spark.so to $PLUGIN_SO ..."
  make -C "$SCRIPT_DIR/plugin" clean all install
}

install_hooks() {
  local theme_hook="$SCRIPT_DIR/plugin/gridline-spark-hook.sh"
  local boot_hook="$SCRIPT_DIR/plugin/gridline-spark-boot.sh"

  echo "Installing Omarchy hooks..."
  # Remove any stale or symlinked legacy hooks first
  rm -f \
    "$HOOKS_DIR/theme-set.d/gridline-spark-hook.sh" \
    "$HOOKS_DIR/post-boot.d/gridline-spark-boot.sh"

  if command -v omarchy >/dev/null 2>&1; then
    omarchy hook install theme-set "$theme_hook"
    omarchy hook install post-boot "$boot_hook"
  else
    echo "Warning: 'omarchy' command not found; installing hooks directly into $HOOKS_DIR." >&2
    install -Dm755 "$theme_hook" "$HOOKS_DIR/theme-set.d/gridline-spark-hook.sh"
    install -Dm755 "$boot_hook" "$HOOKS_DIR/post-boot.d/gridline-spark-boot.sh"
  fi
}

install_bar_plugin() {
  if [[ ! -f "$BAR_PLUGIN_SRC/manifest.json" ]]; then
    return 0
  fi

  echo "Installing Quickshell bar plugin ($BAR_PLUGIN_ID) to $BAR_PLUGIN_DST ..."
  mkdir -p "$BAR_PLUGINS_DIR"
  rm -rf "$BAR_PLUGIN_DST"
  mkdir -p "$BAR_PLUGIN_DST"
  # Copy real files (no symlinks; enforced by omarchy plugin validate)
  cp -rL "$BAR_PLUGIN_SRC/." "$BAR_PLUGIN_DST/"

  if command -v omarchy >/dev/null 2>&1; then
    echo "Validating bar plugin '$BAR_PLUGIN_ID'..."
    omarchy plugin validate "$BAR_PLUGIN_DST"
  fi

  local shell_running=false
  if command -v omarchy-shell >/dev/null 2>&1; then
    if omarchy-shell shell rescanPlugins >/dev/null 2>&1; then
      shell_running=true
      local attempt
      for attempt in {1..10}; do
        if omarchy-shell shell listPlugins 2>/dev/null | grep -q "\"$BAR_PLUGIN_ID\""; then
          break
        fi
        sleep 0.5
      done
    fi
  fi

  if command -v omarchy >/dev/null 2>&1; then
    local enabled=false
    local max_attempts=1
    if [[ "$shell_running" == true ]]; then
      max_attempts=10
    fi
    local attempt
    for ((attempt = 1; attempt <= max_attempts; attempt++)); do
      if omarchy plugin enable "$BAR_PLUGIN_ID" --section right >/dev/null 2>&1; then
        enabled=true
        break
      fi
      sleep 0.5
    done

    if [[ "$enabled" == true ]]; then
      echo "Enabled bar plugin '$BAR_PLUGIN_ID' (section: right)."
    else
      echo "Warning: Could not enable bar plugin '$BAR_PLUGIN_ID' automatically." >&2
      echo "  Enable it manually with: omarchy plugin enable $BAR_PLUGIN_ID --section right" >&2
    fi
  fi
}

reload_if_gridline_active() {
  [[ -f "$CURRENT_THEME_FILE" ]] || return 0
  local current_theme
  current_theme="$(tr -d '[:space:]' < "$CURRENT_THEME_FILE")"
  case "$current_theme" in
    gridline|gridline-crimson|gridline-solar)
      local installed_hook="$HOOKS_DIR/theme-set.d/gridline-spark-hook.sh"
      if [[ -x "$installed_hook" ]]; then
        echo "Reloading gridline-spark for active theme '$current_theme'..."
        "$installed_hook" "$current_theme" || true
      fi
      ;;
  esac
}

check_runtime_deps

if [[ "$PLUGIN_ONLY" == false ]]; then
  install_themes
fi

build_and_install_plugin
install_hooks
install_bar_plugin

if [[ "$PLUGIN_ONLY" == true || "$NO_APPLY" == true ]]; then
  reload_if_gridline_active
else
  if command -v omarchy >/dev/null 2>&1; then
    echo "Applying unified theme 'gridline'..."
    omarchy theme set gridline
  else
    echo "Warning: 'omarchy' command not found; skipped applying theme." >&2
  fi
fi

echo "Gridline v2.0 installed successfully."
