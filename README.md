# Gridline — Omarchy 4 Theme Pack

An immersive, daily-driver **Gridline** theme pack for **Omarchy 4**, combining a deep obsidian-blue void, high-voltage vector optics, machined wireframe geometry, and a custom native Hyprland C++23 border-spark plugin (`gridline-spark.so`).

Every foreground and accent color is tuned for high-legibility daily coding (WCAG 2.1 AA/AAA on the Grid Void `#080e16` base).

![Gridline Desktop Preview](./preview.png)

![Gridline Lock Screen Preview](./preview-unlock.png)

## Included Themes

| Theme | Accent Core | Aesthetic |
|---|---|---|
| **`gridline`** (flagship) | `#00e5ff` Electric Cyan | Deep obsidian void with cyan optics, azure depth, solar amber highlights, and crisp crimson alerts |
| **`gridline-crimson`** | `#ff2e4c` Signal Crimson | High-contrast crimson-core edition pairing obsidian surfaces with energized red vector borders |
| **`gridline-solar`** | `#ff9e22` Solar Amber | Warm solar-amber edition pairing deep obsidian surfaces with golden-amber vector optics |

All three themes include full Omarchy 4 `colors.toml` palettes, `hyprland.lua` compositor configs, complete 11-section Quickshell styling (`shell.*.toml`), deep app themes (`btop.theme`, `helix.toml`, `obsidian.css`), curated 4K wallpapers, and automatic color synchronization with `gridline-spark.so`.

## Flagship Palette (`gridline`)

| Role | Token | Hex | Contrast vs `#080e16` |
|---|---|---|---|
| Deepest Void | `dark_background` | `#05090e` | — |
| Primary Grid | `background` | `#080e16` | — |
| Dark Surface | `lighter_background` | `#0e1824` | — |
| Selection | `selection` | `#1a354d` | — |
| Primary Text | `foreground` | `#e2f4fc` | 17.13:1 (AAA) |
| Secondary Text | `dark_foreground` | `#9ac2d6` | 10.20:1 (AAA) |
| Muted / Comments | `muted` | `#658da8` | 5.47:1 (AA) |
| Pure Ice | `bright_foreground` | `#f2faff` | 18.34:1 (AAA) |
| Electric Cyan | `accent` / `cyan` | `#00e5ff` | 12.59:1 (AAA) |
| Cyan Core Glow | `bright_cyan` | `#6ff7ff` | 15.14:1 (AAA) |
| Grid Azure | `blue` | `#2998ff` | 6.48:1 (AA) |
| Grid Emerald | `green` | `#00d9a3` | 10.56:1 (AAA) |
| Solar Amber | `yellow` / `orange` | `#ff9e22` | 9.37:1 (AAA) |
| Signal Crimson | `red` | `#ff4057` | 5.64:1 (AA) |
| Signal Violet | `magenta` | `#b86bff` | 6.07:1 (AA) |

## Features

- **Canonical Omarchy 4 `colors.toml`** — Auto-generates Alacritty, Kitty, Ghostty, Foot, Neovim (`aether.nvim`), VS Code/Cursor, and CLI tool themes with full Glassy-mode compatibility.
- **Native Hyprland Spark Plugin (`gridline-spark.so`)** — A lightweight C++23 Hyprland window decoration plugin that renders dual-tone traveling light comets with a smooth outer optical bloom halo along window borders, automatically synced to the active Gridline variant via Omarchy `theme-set` and `post-boot` hooks.
- **Gridline Spark Bar Widget (`gridline.spark`)** — A native Omarchy 4 Quickshell bar widget with a custom geometric spark-ring icon that auto-hides on non-Gridline themes. Left-click opens a live slider popover (Quick Presets + Motion / Glow / Comet tabs), right-click toggles quick mute/unmute, and all changes persist to `~/.config/omarchy/gridline-spark.conf`.
- **Precision Hyprland Compositor Styling (`hyprland.lua`)** — Crisp `rounding = 2` geometry, subtle `dim_inactive` depth (`0.06`), cyan optical shadow bloom, smoked obsidian blur, and zero-bounce `gridSnap` bezier animations (with `borderangle` intentionally disabled in favor of `gridline-spark.so`).
- **Full 11-Section Quickshell Coverage (`shell.*.toml`)** — Complete Gridline surface styling across `shell.bar.toml`, `shell.controls.toml`, `shell.image-picker.toml`, `shell.launcher.toml`, `shell.lock.toml`, `shell.menu.toml`, `shell.notifications.toml`, `shell.polkit.toml`, `shell.popups.toml`, `shell.spacing.toml`, and `shell.tooltip.toml`.
- **Deep App Immersion (Git-Install Safe)** — Hand-tuned `helix.toml`, `obsidian.css`, and `btop.theme` matching Gridline's exact palette.
- **4K Wallpapers & Lock Screen Emblem** — Curated 4K static wallpapers, a seamless looping animated wallpaper (`backgrounds/`), and custom lock screen emblem (`unlock.png`).
- **System Integration** — `icons.theme` (`Yaru-blue-dark`), `chromium.theme` (`8,14,22`), and `keyboard.rgb` (`00e5ff`).

## Installation

Choose the install path that fits your setup:

### Option 1: Full Pack + Spark Plugin (Recommended)

Installs all 3 themes (`gridline`, `gridline-crimson`, `gridline-solar`), loads full `hyprland.lua` compositor configs, compiles and installs `gridline-spark.so` to `~/.local/lib/gridline/gridline-spark.so`, registers Omarchy `theme-set` and `post-boot` hooks, installs and enables the `gridline.spark` Quickshell bar widget in `~/.config/omarchy/plugins/gridline.spark`, and applies `gridline`.

**Build prerequisite:** `base-devel` and `hyprland` headers (`sudo pacman -S base-devel hyprland`).

```bash
git clone https://github.com/dchristensen8/omarchy-gridline-theme.git
cd omarchy-gridline-theme
./install.sh
```

Switch between variants at any time:

```bash
omarchy theme set gridline
omarchy theme set gridline-crimson
omarchy theme set gridline-solar
```

**Installer flags:**

- `./install.sh --plugin-only` — Rebuild and reinstall `gridline-spark.so`, hooks, and the `gridline.spark` bar widget only (ideal after a Hyprland update).
- `./install.sh --link` — Symlink the 3 theme directories for local development instead of copying.
- `./install.sh --no-apply` — Install everything without running `omarchy theme set gridline`.

### Option 2: Flagship Theme Only (`omarchy theme install`)

If you only want the flagship `gridline` theme without compiling the C++ Hyprland plugin or installing the sibling variants:

```bash
omarchy theme install https://github.com/dchristensen8/omarchy-gridline-theme
```

> **Note on Omarchy's git-install filter:** When installing directly via `omarchy theme install <url>`, Omarchy applies its security filter to `.git` theme directories. It keeps `colors.toml`, all 11 `shell.*.toml` overrides, `btop.theme`, `chromium.theme`, `helix.toml`, `obsidian.css`, `icons.theme`, `keyboard.rgb`, `backgrounds/`, `unlock.png`, and preview images—while automatically skipping `hyprland.lua` (auto-generating Hyprland colors from `colors.toml` instead), the sibling `variants/`, and the C++ `gridline-spark.so` plugin. Use Option 1 (`./install.sh`) for the full 3-theme pack, custom `hyprland.lua`, and `gridline-spark.so`.

## Configuring `gridline-spark.so`

When you switch themes, the `theme-set` hook loads `gridline-spark.so` for any Gridline variant (and unloads it cleanly for non-Gridline themes) while applying the variant's color preset:

| Theme | `color` | `secondary_color` | `head_color` |
|---|---|---|---|
| `gridline` | `0x00e5ff` | `0x0055aa` | `0xf2faff` |
| `gridline-crimson` | `0xff2e4c` | `0x8a1024` | `0xfff5f7` |
| `gridline-solar` | `0xff9e22` | `0x8f4700` | `0xfffaf0` |

### Gridline Spark Bar Widget (`gridline.spark`)

`./install.sh` installs and enables the native Omarchy 4 Quickshell bar widget (`~/.config/omarchy/plugins/gridline.spark`, placed in the `right` bar section by default):

- **Custom geometric spark-ring icon** — Styled to match the active Gridline accent and automatically hides when you switch to any non-Gridline theme.
- **Left-click live slider popover** — Opens an interactive tuning panel with **Quick Presets** plus **Motion**, **Glow**, and **Comet** tabs to adjust speed, runner count, direction, bloom halo, and tail geometry in real time.
- **Right-click quick mute/unmute** — Instantly pauses or resumes the border spark effect without opening the popover.
- **Automatic persistence** — Every change made in the widget writes directly to `~/.config/omarchy/gridline-spark.conf` so your tuning survives theme switches and reboots.

You can reposition or disable the widget at any time with Omarchy's plugin CLI:

```bash
omarchy bar move gridline.spark --section centerEnd
omarchy plugin disable gridline.spark
```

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
2. **Theme preset colors** (`color`, `secondary_color`, `head_color` set by the `theme-set` hook—never clobbers your motion, glow, or behavior tweaks)
3. **`~/.config/hypr/looknfeel.lua`** (re-evaluated automatically on theme switches if it references `gridline_spark`)
4. **`~/.config/omarchy/gridline-spark.conf`** (highest priority; persists across theme switches and uninstalls)

#### Via `~/.config/omarchy/gridline-spark.conf`

Create `~/.config/omarchy/gridline-spark.conf` with `key = value` lines (comments starting with `#` are ignored):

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

This unloads `gridline-spark.so`, removes `~/.local/lib/gridline/gridline-spark.so`, removes both Omarchy hooks (`theme-set.d` and `post-boot.d`), disables and removes the `gridline.spark` Quickshell bar widget (`~/.config/omarchy/plugins/gridline.spark`), and removes the three installed themes (`gridline`, `gridline-crimson`, `gridline-solar`). Your personal `~/.config/omarchy/gridline-spark.conf` (if created) is left untouched.

## Verifying Palette Resolution

```bash
omarchy-theme-color --file ./colors.toml --all
```

## License

MIT — see [LICENSE](./LICENSE).
