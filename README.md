# Gridline v2.0 — Dynamic Adaptive Theme for Omarchy 4

An immersive, daily-driver **Gridline** theme for **Omarchy 4**, combining a deep obsidian void, high-voltage vector optics, live full-spectrum color adaptation, smooth HSL wallpaper crossfading, a native Hyprland C++23 border-spark plugin (`gridline-spark.so`), and the **Gridline Control Center** Quickshell bar widget (`gridline.spark`).

In **v2.0**, the former static theme variants (`gridline`, `gridline-crimson`, `gridline-solar`) are unified into **one single adaptive package (`gridline`)**. Switch effortlessly between flagship presets or any custom hue (0°–360° / `#RRGGBB`) directly from your status bar with zero screen flash and automatic WCAG AAA contrast guarantees.

![Gridline Desktop Preview](./preview.png)

![Gridline Lock Screen Preview](./preview-unlock.png)

## What's New in v2.0

- **Single Unified Package** — No more duplicate theme directories. `gridline-crimson` and `gridline-solar` are retired as separate themes and built in as instant presets alongside Electric Cyan, Matrix Neon, Laser Magenta, and full custom hue selection.
- **Gridline Control Center (`gridline.spark`)** — Live Quickshell bar popover with a **Color** tab (5 quick presets, continuous 0°–360° Spectrum Hue slider, custom `#RRGGBB` input) plus **Motion**, **Glow**, and **Comet** tabs and right-click spark mute.
- **Zero-Stutter Live Scrubbing** — Dragging the hue slider updates Hyprland dual-tone active borders and `gridline-spark.so` uniforms directly via coalesced `hyprctl eval` Lua IPC with zero disk I/O.
- **Algorithmic WCAG AAA Palette Derivation (`tools/gridline-palette.py`)** — Derives the full Grid Void surface hierarchy (`darker_background` → `lighter_background`), tinted high-contrast foregrounds (body text CR > 12:1, muted CR ≥ 4.5:1 across all 360°), dual-tone 45° border gradients, and spark uniforms from any accent hue or hex.
- **Smooth Active-Wallpaper HSL Tinting (`tools/gridline-tint-wallpaper.py`)** — Retains whichever wallpaper you currently have selected (4K stills or animated video), rotates its hue accurately from pristine `backgrounds-master/` originals via ImageMagick (`-modulate`) or FFmpeg (`hue`), caches results under `~/.cache/omarchy/gridline/wallpapers/<hex>/`, and crossfades smoothly through Omarchy Shell's reveal shader.
- **Full Desktop & Terminal Synchronization (`tools/gridline-apply-color`)** — Atomically updates `colors.toml` and `gridline-spark.conf`, pushes live theme payloads to `omarchy-shell`, re-renders all Omarchy app templates (`foot`, `ghostty`, `kitty`, `alacritty`, `helix`, `btop`, `obsidian`, `neovim`), and reloads live terminals automatically.

## Built-In Presets (Plus Full 360° Custom Spectrum)

| Preset | Accent Hex | Hue | Aesthetic |
|---|---|---|---|
| **Electric Cyan** *(default)* | `#00e5ff` | `186.1°` | Flagship deep obsidian-cyan void with azure depth and crisp ice foregrounds |
| **Signal Crimson** | `#ff2e4c` | `351.4°` | High-voltage crimson optics paired with dark obsidian surfaces |
| **Solar Amber** | `#ff9e22` | `33.7°` | Warm golden-amber vector optics on deep charcoal surfaces |
| **Matrix Neon** | `#00ff66` | `144.0°` | Phosphor-green cybergrid highlights |
| **Laser Magenta** | `#e066ff` | `287.0°` | Hyper-grid synth violet and magenta optics |
| **Custom** | Any `#RRGGBB` | `0°–360°` | Real-time continuous spectrum slider or direct hex entry |

## Default Electric Cyan Palette (`#00e5ff`)

| Role | Token | Hex | Contrast vs `#0a1314` |
|---|---|---|---|
| Deepest Void | `darker_background` | `#030707` | — |
| Bar / Dock Void | `dark_background` | `#060c0c` | — |
| Primary Grid | `background` | `#0a1314` | — |
| Elevated Surface | `lighter_background` | `#101c1e` | — |
| Selection | `selection` | `#19474d` | — |
| Primary Text | `foreground` | `#ecf3f4` | > 16:1 (AAA) |
| Secondary Text | `dark_foreground` | `#a2c9cd` | > 10:1 (AAA) |
| Muted / Comments | `muted` | `#669da3` | > 5.5:1 (AA) |
| Pure Ice | `bright_foreground` | `#f8fbfb` | > 18:1 (AAA) |
| Flagship Accent | `accent` | `#00e5ff` | > 12:1 (AAA) |

## Installation

Choose the install path that fits your setup:

### Option 1: Full v2.0 Suite (Recommended)

Installs the unified `gridline` theme, pristine `backgrounds-master/` originals, dynamic color/wallpaper tools (`tools/`), dynamic `hyprland.lua` compositor styling, compiles and installs `gridline-spark.so` to `~/.local/lib/gridline/gridline-spark.so`, registers Omarchy `theme-set` and `post-boot` hooks, installs and enables the **Gridline Control Center** bar widget (`~/.config/omarchy/plugins/gridline.spark`), removes any deprecated v1 variants (`gridline-crimson`, `gridline-solar`), and applies `gridline`.

**Prerequisites (Arch / Omarchy):**

- Build dependencies (for `gridline-spark.so`): `sudo pacman -S base-devel hyprland`
- Runtime dependencies (for live color & wallpaper switching): `python`, `jq`, `imagemagick` (and optional `ffmpeg` for video wallpaper tinting)

```bash
git clone https://github.com/dchristensen8/omarchy-gridline-theme.git
cd omarchy-gridline-theme
./install.sh
```

**Installer flags:**

- `./install.sh --plugin-only` — Rebuild and reinstall `gridline-spark.so`, hooks, and the `gridline.spark` bar widget only (ideal after a Hyprland update).
- `./install.sh --link` — Symlink the theme directory for local development instead of copying.
- `./install.sh --no-apply` — Install everything without running `omarchy theme set gridline`.

### Option 2: Base Theme Only (`omarchy theme install`)

If you only want the flagship Electric Cyan `gridline` theme without compiling the C++ Hyprland plugin or installing the interactive bar widget:

```bash
omarchy theme install https://github.com/dchristensen8/omarchy-gridline-theme
```

> **Note on Omarchy's git-install filter:** When installing directly via `omarchy theme install <url>`, Omarchy applies its security filter to `.git` theme directories. It keeps `colors.toml`, all 11 `shell.*.toml` overrides, `btop.theme`, `chromium.theme`, `helix.toml`, `obsidian.css`, `icons.theme`, `keyboard.rgb`, `backgrounds/`, `unlock.png`, and preview images—while automatically skipping `hyprland.lua` (auto-generating Hyprland colors from `colors.toml` instead), the C++ `gridline-spark.so` plugin, and the Quickshell bar widget. Use Option 1 (`./install.sh`) for the complete v2.0 dynamic color & spark experience.

## Using Dynamic Color Switching

### Via the Gridline Control Center Bar Widget (`gridline.spark`)

`./install.sh` installs and enables the native Omarchy 4 Quickshell bar widget in the `right` bar section (auto-hides automatically when you switch to any non-Gridline theme):

- **Left-click** opens the **Gridline Control Center** popover:
  - **Color** — Click any of the 5 presets, scrub the continuous 0°–360° Spectrum Hue slider with live border/spark feedback, or enter any `#RRGGBB` hex value. Releasing the slider smoothly crossfades your active wallpaper and syncs the entire desktop and all open terminals.
  - **Motion / Glow / Comet** — Live sliders for runner speed, count, direction, outer optical bloom halo, tail geometry, and window behavior.
- **Right-click** toggles quick mute/unmute of the border spark effect.
- **Automatic persistence** — Settings write atomically to `~/.config/omarchy/gridline-spark.conf` and `~/.config/omarchy/themes/gridline/colors.toml` so your chosen palette survives theme refreshes and reboots.

Reposition or disable the widget at any time with Omarchy's CLI:

```bash
omarchy bar move gridline.spark --section centerEnd
omarchy plugin disable gridline.spark
```

### Via the Command Line

You can also switch Gridline's entire desktop palette, borders, spark plugin, active wallpaper, and open terminals directly from any shell or script:

```bash
~/.config/omarchy/themes/gridline/tools/gridline-apply-color "#ff2e4c"   # Signal Crimson
~/.config/omarchy/themes/gridline/tools/gridline-apply-color "#ff9e22"   # Solar Amber
~/.config/omarchy/themes/gridline/tools/gridline-apply-color "#00e5ff"   # Electric Cyan
~/.config/omarchy/themes/gridline/tools/gridline-apply-color 275         # Custom hue (degrees)
```

## Configuring `gridline-spark.so`

When you switch themes, the `theme-set` hook loads `gridline-spark.so` for `gridline` (and unloads it cleanly for non-Gridline themes), resolving the active accent color dynamically from `colors.toml` and `~/.config/omarchy/gridline-spark.conf`.

### All 20 Configuration Options (`plugin:gridline_spark:*`)

#### Motion & Count

| Option | Type | Default | Range | Description |
|---|---|---|---|---|
| `lap_seconds` | float | `11.0` | `0.5` – `120.0` | Seconds per full window-perimeter lap |
| `direction` | int | `1` | `-1` – `1` | Travel direction: `1` clockwise, `-1` counter-clockwise |
| `spark_count` | int | `1` | `1` – `4` | Number of evenly spaced spark runners around the border |
| `fps` | int | `60` | `15` – `144` | Animation refresh cadence in frames per second |

#### Comet & Color

| Option | Type | Default | Range | Description |
|---|---|---|---|---|
| `color` | color | `0x00e5ff` | `0xRRGGBB` | Primary comet tail color near the head |
| `secondary_color` | color | `0x0055aa` | `0xRRGGBB` | Tail-end color for dual-tone gradient drop-off |
| `head_color` | color | `0xf2faff` | `0xRRGGBB` | Bright core color at the spark's leading tip |
| `opacity` | float | `1.0` | `0.0` – `1.0` | Master alpha multiplier for the comet |
| `tail_fraction` | float | `0.18` | `0.02` – `0.85` | Comet tail length as a fraction of window perimeter |
| `tail_falloff` | float | `1.85` | `0.5` – `5.0` | Exponential fade curve along the tail |
| `head_length` | float | `8.0` | `2.0` – `40.0` | Leading spark core length in logical pixels |
| `segments` | int | `48` | `16` – `96` | Straight-edge subdivision count per runner |

#### Outer Glow / Bloom Halo

| Option | Type | Default | Range | Description |
|---|---|---|---|---|
| `glow_enabled` | bool | `true` | `true` / `false` | Enables the outer optical bloom pass around the border |
| `glow_radius` | float | `10.0` | `0.0` – `24.0` | Outward bloom reach in logical pixels beyond the border |
| `glow_intensity` | float | `0.45` | `0.0` – `1.0` | Peak alpha multiplier for bloom layers |
| `glow_length` | float | `0.14` | `0.02` – `0.5` | Longitudinal bloom span as a fraction of window perimeter |
| `glow_layers` | int | `4` | `1` – `6` | Number of concentric outward bloom shells |

#### Window Behavior

| Option | Type | Default | Range | Description |
|---|---|---|---|---|
| `active_only` | bool | `true` | `true` / `false` | Render only on the focused window (`false` also animates inactive windows) |
| `inactive_opacity` | float | `0.30` | `0.0` – `1.0` | Alpha multiplier for inactive windows when `active_only = false` |
| `hide_fullscreen` | bool | `true` | `true` / `false` | Skip rendering on true fullscreen windows |

### Customizing Your Settings

Settings are resolved in the following precedence order (highest wins):

1. **Compiled plugin defaults**
2. **Active theme accent** (resolved from `colors.toml` by the `theme-set` hook—never clobbers your motion, glow, or behavior tweaks)
3. **`~/.config/hypr/looknfeel.lua`** (re-evaluated automatically on theme switches if it references `gridline_spark`)
4. **`~/.config/omarchy/gridline-spark.conf`** (highest priority; persists across theme switches and uninstalls)

#### Via `~/.config/omarchy/gridline-spark.conf`

Create or edit `~/.config/omarchy/gridline-spark.conf` with `key = value` lines (comments starting with `#` are ignored):

```ini
# Dual counter-clockwise runners with a softer bloom
spark_count = 2
direction = -1
lap_seconds = 14.0
glow_radius = 12.0
glow_intensity = 0.5
active_only = false
inactive_opacity = 0.25
```

#### Via `~/.config/hypr/looknfeel.lua`

```lua
hl.config({
  plugin = {
    gridline_spark = {
      spark_count = 2,
      lap_seconds = 12.0,
      glow_radius = 10.0,
    },
  },
})
```

## Rebuilding After Hyprland Updates

Hyprland C++ plugins are compiled against the installed Hyprland ABI. After a `hyprland` package upgrade, rebuild and reload `gridline-spark.so` in one command:

```bash
cd omarchy-gridline-theme
./install.sh --plugin-only
```

## Uninstalling

```bash
cd omarchy-gridline-theme
./uninstall.sh
```

This unloads `gridline-spark.so`, removes `~/.local/lib/gridline/gridline-spark.so`, removes both Omarchy hooks (`theme-set.d` and `post-boot.d`), disables and removes the `gridline.spark` Quickshell bar widget (`~/.config/omarchy/plugins/gridline.spark`), removes the installed `gridline` theme (including `backgrounds-master/`, `tools/`, and any leftover v1 variants), and purges the wallpaper tint cache (`~/.cache/omarchy/gridline`). Your personal `~/.config/omarchy/gridline-spark.conf` (if created) is left untouched.

## Verification & Testing

```bash
# Run full v2.0 WCAG contrast, input validation, atomic write, and wallpaper cache test suite
python3 tests/verify-gridline-v2.py

# Verify Omarchy palette resolution
omarchy-theme-color --file ./colors.toml --all
```

## License

MIT — see [LICENSE](./LICENSE).
