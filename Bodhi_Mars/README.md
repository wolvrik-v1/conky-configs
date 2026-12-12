# MARS

A Mars-themed Conky family for Bodhi Linux / Moksha, styled as instrument panels for a Jezero mission desk. It includes mission clocks, rover telemetry, weather, sky, communications, and now-playing widgets.

**This project was made with AI assistance, for fun, for personal use on Bodhi Linux/Moksha. It is shared in case others want them. It was created because there were not many wallpapers matching these existing themes.**

## Widgets

- `mars-clock` — Mars local mean solar time (LMST) clock for Jezero, with sol readout.
- `mars-earth-clock` — Earth local-time companion clock in the same Mars-family instrument style.
- `mars-sol` — Mars sol/time panel.
- `mars-weather` — MEDA weather/archive panel (NASA PDS Release 17, with Sol Index fallback).
- `mars-sky` — Mars sky/horizon instrument.
- `mars-perseverance` — Perseverance rover status panel.
- `mars-camera` — latest Mars raw image panel.
- `mars-comms` — local/network communications panel.
- `mars-pianobar` — now-playing panel for pianobar.

## Data sources / behavior

- Mars weather data is fetched by `mars-weather/fetch_weather.py` from NASA PDS MEDA Release 17 and can fall back to Sol Index when needed.
- Rover/camera widgets use their local Python fetchers and cache results under `~/.cache/conky/`.
- Several widgets are local-only instruments (no external API): `mars-clock`, `mars-earth-clock`, `mars-sol`, `mars-sky`, `mars-comms`.
- `mars-pianobar` reads local pianobar/now-playing state used by the Conky setup.

## Requirements

- Conky 1.10+ with Lua/Cairo support (`conky-all` on Debian/Ubuntu/Bodhi)
- Python 3 (for weather/rover/camera/sky fetchers)
- Network access for Mars weather/rover/camera updates
- Fonts: `DejaVu Sans`, `DejaVu Sans Mono` (common on Bodhi/Debian systems)

## Install

From this `Bodhi_Mars` directory:

```sh
mkdir -p ~/.conky
cp -r mars-clock mars-earth-clock mars-sol mars-weather mars-sky mars-perseverance mars-camera mars-comms mars-pianobar ~/.conky/
cp Bodhi_Mars-launch.sh ~/.conky/
chmod +x ~/.conky/Bodhi_Mars-launch.sh
```

## Run

Launch all widgets:

```sh
~/.conky/Bodhi_Mars-launch.sh
```

The launcher starts Python fetchers for weather/sky/perseverance/camera, then launches the Conky widgets.

You can also launch a widget manually, for example:

```sh
conky -c ~/.conky/mars-clock/bodhi_mars_clock.conf
```

## Notes

- Widget positions are set in each widget's `.conf` file (`alignment`, `gap_x`, `gap_y`). Adjust for your display.
- Weather/rover/camera data may be delayed or unavailable depending on upstream NASA/PDS/API availability; widgets keep cached data when possible.
- Mars weather values are archive-derived mission data (not real-time Earth weather).
- For Bodhi Linux / Moksha, you can also add the launcher to Startup Applications.

## Wallpapers

Matching Mars wallpaper files are included in `wallpapers/`.

## Credits

- Mars MEDA weather/archive data: NASA/JPL-Caltech/CAB(CSIC-INTA) via NASA PDS Atmospheres Node.
- Sol Index API fallback/data source used by fetchers: api.solindex.net.
- Mars raw images/feed used by camera fetcher: NASA/JPL mars.nasa.gov raw image feed.
- Bodhi Linux / Moksha desktop: https://www.bodhilinux.com/

## License

GNU General Public License v3.0 — see `LICENSE`.
