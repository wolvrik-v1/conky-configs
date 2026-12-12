# Bodhi Sail Glass

A stained-glass inspired Bodhi Linux / Moksha Conky pair: an analog clock and a Pianobar now-playing panel, designed to sit over the matching Bodhi Sail stained-glass wallpaper.

This package includes the two Lua/Cairo Conky widgets, the matching wallpaper (`.jpg` and `.edj`), and a desktop screenshot.

## AI assistance disclaimer

I work with AI openly and unabashedly when building these Conky configs, Lua scripts, wallpaper packages, and documentation. I made this for fun and for my own Bodhi Linux / Moksha desktop because there were not many wallpapers that matched existing themes and I wanted more options. I’m sharing it in case anyone else would like it too. It was reviewed and tested by hand on Bodhi Linux / Moksha with Conky 1.12.2, but it is provided as-is, with no warranty. Use, modify, and redistribute at your own risk; review the files before running them on your system.

## What is included

- `clock/` — Bodhi Sail Glass analog clock (`bodhi_sail_glass_clock.conf` + `.lua`).
- `pianobar/` — Bodhi Sail Glass Pianobar now-playing panel (`bodhi_sail_glass_pianobar.conf` + `.lua`).
- `wallpapers/` — `BodhiSailStainedGlass.jpg` and matching `BodhiSailStainedGlass.edj`.
- `screenshot.png` — desktop example.
- `Bodhi_Sail_Glass` — optional wrapper for start/stop/restart/status.

## Requirements

- Conky 1.12.2 with Lua/Cairo support (`conky-all` on Debian/Ubuntu/Mint).
- X11. These configs are not for Wayland.
- DejaVu Sans / DejaVu Sans Mono fonts (common on Bodhi/Debian-based systems).
- For the Pianobar panel: `pianobar`, plus a working Pianobar status bridge that writes `~/.cache/conky/pianobar-widget.status` and cover art to `~/.config/pianobar/coverArt.jpg`.
- Optional for cover-art processing in the panel: `ffmpeg`.

## Install

Download and unzip `Bodhi_Sail_Glass-conky.zip`, then copy the folder into `~/.conky`:

```bash
mkdir -p ~/.conky
cp -r Bodhi_Sail_Glass-conky/Bodhi_Sail_Glass ~/.conky/Bodhi_Sail_Glass
chmod +x ~/.conky/Bodhi_Sail_Glass/Bodhi_Sail_Glass
```

If you already placed the `Bodhi_Sail_Glass` folder somewhere else, copy that folder instead. The widgets expect to live at `~/.conky/Bodhi_Sail_Glass/`.

Optional wallpaper install: copy `wallpapers/BodhiSailStainedGlass.jpg` and/or `wallpapers/BodhiSailStainedGlass.edj` into your normal wallpaper folder and select them through Moksha.

## Run

Start both:

```bash
~/.conky/Bodhi_Sail_Glass/Bodhi_Sail_Glass start
~/.conky/Bodhi_Sail_Glass/Bodhi_Sail_Glass status
~/.conky/Bodhi_Sail_Glass/Bodhi_Sail_Glass stop
```

Or launch individually:

```bash
conky -c ~/.conky/Bodhi_Sail_Glass/clock/bodhi_sail_glass_clock.conf &
conky -c ~/.conky/Bodhi_Sail_Glass/pianobar/bodhi_sail_glass_pianobar.conf &
```

## Tuning

- Position: edit `alignment`, `gap_x`, and `gap_y` in the matching `.conf`.
- Clock size: the clock is drawn for a 190x190 window; keep `minimum_width`/`minimum_height`/`maximum_width` in step if you resize.
- Pianobar panel size: edit `minimum_width`, `minimum_height`, and `maximum_width` in `pianobar/bodhi_sail_glass_pianobar.conf`.
- Colours: edit the palette values near the top of the `.lua` files.

## Notes

- The Pianobar panel reads the shared status file used by the author's Pianobar Conky setup. If no status/cover art is available, it shows an idle/awaiting state.
- The wallpaper and Conky names are kept as `Bodhi_Sail_Glass` so the installed path matches the Lua `lua_load` paths.

## Credits / provenance

- Wallpaper: `BodhiSailStainedGlass` (`.jpg`/`.edj`) and screenshot supplied for this package; original upstream source/provenance not verified.
- Lua/Cairo widget code and packaging: original work for this repository, created with AI assistance.
- See the repository [`ATTRIBUTION.md`](../ATTRIBUTION.md) and [`LICENSE`](../LICENSE) for repository-wide provenance and license details.
