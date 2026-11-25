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
CURRENT_THEME_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/current/theme.name"

PLUGIN_ONLY=false
LINK_MODE=false
NO_APPLY=false

usage() {
  cat <<'EOF'
Usage: ./install.sh [OPTIONS]

Install the Gridline Omarchy 4 theme pack (gridline, gridline-crimson,
gridline-solar), build/install the gridline-spark Hyprland plugin, and
install the gridline.spark Quickshell bar widget.

Options:
  --plugin-only   Rebuild and reinstall gridline-spark.so, hooks, and the
                  gridline.spark bar widget only (useful after a Hyprland upgrade)
  --link          Symlink theme directories for local development instead of copying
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

install_themes() {
  mkdir -p "$THEMES_DIR"

  if [[ "$LINK_MODE" == true ]]; then
    echo "Linking themes into $THEMES_DIR ..."
    rm -rf "$THEMES_DIR/gridline"
    ln -sfn "$SCRIPT_DIR" "$THEMES_DIR/gridline"

    for variant in gridline-crimson gridline-solar; do
      if [[ -d "$SCRIPT_DIR/variants/$variant" ]]; then
        rm -rf "$THEMES_DIR/$variant"
        ln -sfn "$SCRIPT_DIR/variants/$variant" "$THEMES_DIR/$variant"
      fi
    done
  else
    echo "Installing themes into $THEMES_DIR ..."
    rm -rf "$THEMES_DIR/gridline"
    mkdir -p "$THEMES_DIR/gridline"

    shopt -s nullglob
    for entry in "$SCRIPT_DIR"/*; do
      base="$(basename "$entry")"
      case "$base" in
        .git|.gitignore|variants|plugin|bar-plugin|install.sh|uninstall.sh|LICENSE|README.md)
          continue
          ;;
      esac
      cp -a "$entry" "$THEMES_DIR/gridline/"
    done
    shopt -u nullglob

    for variant in gridline-crimson gridline-solar; do
      if [[ -d "$SCRIPT_DIR/variants/$variant" ]]; then
        rm -rf "$THEMES_DIR/$variant"
        cp -a "$SCRIPT_DIR/variants/$variant" "$THEMES_DIR/$variant"
      fi
    done
  fi
}

unload_plugin_if_loaded() {
  if ! command -v hyprctl >/dev/null 2>&1; then
    return 0
  fi

  if hyprctl plugin list 2>/dev/null | grep -q "Plugin gridline-spark"; then
    echo "Unloading active gridline-spark plugin..."
    hyprctl plugin unload "$PLUGIN_SO" >/dev/null 2>&1 || true
    hyprctl plugin unload "$SCRIPT_DIR/plugin/gridline-spark.so" >/dev/null 2>&1 || true
  fi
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
      # Wait for the async rescan to register the plugin before enabling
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
    echo "Applying theme 'gridline'..."
    omarchy theme set gridline
  else
    echo "Warning: 'omarchy' command not found; skipped applying theme." >&2
  fi
fi

echo "Done."
