# AniMe Matrix (`mati.animatrix`)

Native Omarchy shell bar plugin for changing the **ASUS ROG Zephyrus G14 AniMe Matrix** lid LED animation and background using `asusctl` / `asusd`.

## Features

- **Live preview gallery** of all stock ASUS animations (`/usr/share/asusd/anime/`) plus your own custom GIF/PNG/JPG/WebP library (`~/.config/omarchy/animatrix/`).
- **One-click switching** with automatic `pixel-gif` / `pixel-image` (74×36 1:1) vs scaled `gif` / `image` detection and fallback.
- **Import any file** via Omarchy's native desktop file picker (`omarchy-file-select`) — non-PNG images are automatically converted to cached PNGs with ImageMagick (`magick`).
- **Clean background playback** — tracks and replaces the active `asusctl` looping GIF process cleanly so animations never overlap or flicker, and automatically restores your last background on shell startup.
- **Full hardware controls**: display power toggle, brightness (`Off` / `Low` / `Med` / `High`), built-in firmware animations, placement adjustments (render mode, scale, angle, intensity), and power-saving rules (off on battery / lid close / suspend).
- **Bar shortcuts & IPC**:
  - Left-click bar icon: open/close panel
  - Right-click bar icon: toggle AniMe Matrix display on/off
  - Middle-click bar icon: cycle to next animation
  - Keyboard inside panel: arrows/`hjkl`, `Enter` to apply, `/` to filter, `n`/`p` for next/previous, `t` to toggle display, `Esc` to close
  - IPC commands:
    - `omarchy-shell mati.animatrix toggle`
    - `omarchy-shell mati.animatrix next`
    - `omarchy-shell mati.animatrix prev`
    - `omarchy-shell mati.animatrix toggleDisplay`
    - `omarchy-shell mati.animatrix clear`
    - `omarchy-shell mati.animatrix set "/path/to/animation.gif"`

## Requirements

- ASUS ROG laptop with AniMe Matrix hardware (e.g. Zephyrus G14 `GA401`/`GA402`)
- `asusctl` and running `asusd` service (`xyz.ljones.Asusd` on D-Bus)
- Optional: `imagemagick` (`magick`) for importing `.jpg`/`.webp`/`.bmp` images

## Custom Backgrounds

Drop `.gif`, `.png`, `.jpg`, `.jpeg`, or `.webp` files into:

```text
~/.config/omarchy/animatrix/
```

or click **+ Import file** inside the plugin panel.
