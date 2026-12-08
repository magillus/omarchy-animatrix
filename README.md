# AniMe Matrix for Omarchy

Native [Omarchy](https://omarchy.org/) shell bar plugin for controlling the **ASUS ROG Zephyrus G14 AniMe Matrix** external LED lid animation and background on Linux via `asusctl` / `asusd`.

![AniMe Matrix Omarchy plugin preview](preview.png)

## Features

- **Live preview gallery** of all stock ASUS animations in `/usr/share/asusd/anime/` plus your own custom library in `~/.config/omarchy/animatrix/`.
- **Automatic pixel vs. scaled rendering** — detects diagonal pixel-perfect assets (`<= 74x36`, using `asusctl anime pixel-gif` / `pixel-image`) vs. arbitrary images/GIFs (`gif` / `image`) with automatic fallback.
- **Import any image or GIF** directly from the panel via Omarchy's native file chooser (`omarchy-file-select`). Non-PNG images (`.jpg`, `.jpeg`, `.webp`, `.bmp`) are automatically converted to cached PNGs with ImageMagick (`magick`).
- **Clean background playback & auto-restore** — tracks and cleanly replaces the looping `asusctl` player PID so animations never overlap or flicker, and automatically restores your last chosen animation when `omarchy-shell` starts.
- **Full hardware controls**:
  - Master display power toggle
  - Brightness selector (`Off`, `Low`, `Med`, `High`)
  - Built-in firmware awake animations (`Binary Banner Scroll`, `ROG Logo Glitch`)
  - Render mode (`Auto`, `Pixel 1:1`, `Scaled`) and placement sliders (`Scale`, `Angle`, `Intensity`)
  - Power rules (`Turn off on battery`, `Turn off when lid closed`, `Turn off on suspend`)
- **Theme, language, and accessibility native** — inherits Omarchy's live theme colors/fonts, respects `omarchy toggle animations`, follows Omarchy's language setting via `i18n/en.json`, and supports full keyboard navigation.

## Supported Hardware

- ASUS ROG laptops with an **AniMe Matrix** LED lid supported by `asusctl` / `asusd` (tested on **ROG Zephyrus G14 `GA401IVC`**; also compatible with other `GA401` / `GA402` AniMe Matrix models).

## Requirements

- [Omarchy](https://omarchy.org/) Linux with `omarchy-shell`
- `asusctl` and a running `asusd` systemd service (`xyz.ljones.Asusd` exposing `/xyz/ljones/aura/anime` on D-Bus):
  ```bash
  sudo pacman -S asusctl
  sudo systemctl enable --now asusd
  ```
- `python3` and `busctl` (included with Arch/systemd)
- **Optional:** `imagemagick` (`magick`) for importing `.jpg`, `.jpeg`, `.webp`, or `.bmp` images

## Installation

Install directly from Git using the Omarchy plugin CLI:

```bash
omarchy plugin add https://github.com/<your-github-username>/omarchy-animatrix.git --enable
```

### Update

```bash
omarchy plugin update mati.animatrix
```

### Remove

```bash
omarchy plugin remove mati.animatrix
```

To also remove saved state, cache, or custom animations:

```bash
rm -rf ~/.local/state/omarchy-animatrix ~/.cache/omarchy-animatrix
# Optional: remove your custom uploaded GIFs/images
# rm -rf ~/.config/omarchy/animatrix
```

## Usage

### Bar Icon Controls

- **Left-click:** open or close the AniMe Matrix panel
- **Right-click:** toggle the AniMe Matrix display on/off
- **Middle-click:** cycle to the next animation

### Panel Keyboard Shortcuts

- `Arrow keys` / `h` `j` `k` `l`: navigate the animation grid
- `Enter`: apply the selected animation
- `/`: focus the search filter
- `n` / `p`: next / previous animation
- `t`: toggle display power on/off
- `Tab`: switch to neighboring bar panels
- `Esc`: close the panel

### Adding Custom Backgrounds & GIFs

Click **+ Import file** in the panel, or drop `.gif`, `.png`, `.jpg`, `.jpeg`, or `.webp` files into:

```text
~/.config/omarchy/animatrix/
```

Custom files appear under the **Mine** category and can be removed directly from the card hover menu (`×`).

### IPC & Hyprland Keybindings

The plugin exposes `ShellIpc` commands under `mati.animatrix`:

```bash
omarchy-shell mati.animatrix toggle
omarchy-shell mati.animatrix next
omarchy-shell mati.animatrix prev
omarchy-shell mati.animatrix toggleDisplay
omarchy-shell mati.animatrix clear
omarchy-shell mati.animatrix set "/path/to/animation.gif"
omarchy-shell mati.animatrix status
```

Example `~/.config/hypr/bindings.lua` binding to cycle AniMe Matrix animations:

```lua
o.bind("SUPER CTRL", "A", "Cycle AniMe Matrix", "exec, omarchy-shell mati.animatrix next")
```

## Configuration

Available inline plugin setting in `~/.config/omarchy/shell.json`:

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| `autoRestore` | `boolean` | `true` | Automatically restore the last active animation when `omarchy-shell` starts |

## Development & Testing

Validate against Omarchy's plugin manifest schema and run the unit test suite:

```bash
omarchy plugin validate .
python3 -m unittest -v tests/test_plugin.py
```

Sync local edits into `~/.config/omarchy/plugins/mati.animatrix` in-place (preserving `omarchy-shell` hot-reload):

```bash
./install.sh
```

## License

[MIT](LICENSE)
