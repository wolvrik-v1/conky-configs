# Harbor — Nautical Conky Collection

A warm brass-and-sea-glass instrument set for Bodhi Linux / Moksha: eight widgets across seven folders, built with Lua/Cairo and modern Conky syntax.

The set covers time, weather, marine forecast, AIS traffic, sun/moon, and now playing. The look is deliberately nautical — brass rims, rivets, cream lettering, deep sea-glass panels — not a cyber or flat-UI theme.

![Harbor collection](screenshot.png)

## What is included

- `harbor-clock/` — brass analog clock and date plate.
- `harbor-weather/` — current wind, temperature, pressure, waves, alerts, and conditions.
- `harbor-forecast/` — hourly marine forecast strip.
- `harbor-radar/` — AIS radar scope plus `Harbor Board`, a nearest-vessels table. Both share one fetcher.
- `harbor-conditions/` — paged Harbor Traffic list with AIS class colours and age.
- `harbor-sunmoon/` — sun and moon rise/set, moon phase, and day/night state.
- `harbor-nowplaying/` — pianobar now-playing panel with album art, progress, and state.
- `wallpapers/` — `BodhiSail.jpg` and matching `BodhiSail.edj`.
- `Harbor` — optional group wrapper for start, stop, restart, and status.

Eight widgets, seven folders: Radar and Board live together in `harbor-radar/`.

## Requirements

- Conky 1.12.2 with Lua/Cairo support (`conky-all` on Debian/Ubuntu/Mint). Tested on 1.12.2.
- X11. These configs are not for Wayland.
- Python 3.7+ (tested on 3.10.12). Both fetchers use the standard library only; no `pip` packages are required.
- Bash 4+ (tested on 5.1.16) for the wrappers, and GNU coreutils `stat` (tested on 8.32) for Now Playing cover refresh.
- `DejaVu Sans` and `DejaVu Sans Mono` from your distro.
- Network access for AIS, weather, and alerts.
- Optional for Now Playing: `pianobar` (tested with 2020.11.28), `ffmpeg` (tested with 4.4.2), and a working pianobar status bridge that writes `~/.cache/conky/pianobar-widget.status`.

No API keys are required.

Tested desktop: Bodhi Linux / Moksha on an Ubuntu 22.04 base, 1920x1080 and dual-screen layouts.

## Easy install

1. Download `Harbor-conky.zip`.
2. Unzip it.
3. Run the installer:

```bash
./Harbor-conky/install.sh
```

It installs everything into `~/.conky` and starts the set. Check it with `~/.conky/Harbor status`; stop it with `~/.conky/Harbor stop`.

If you downloaded the zip to `~/Downloads`:

```bash
cd ~/Downloads
unzip Harbor-conky.zip
./Harbor-conky/install.sh
```

To install without starting:

```bash
./Harbor-conky/install.sh --no-start
~/.conky/Harbor start
```

The installer checks for Conky and Python 3 before copying anything.

### Manual install

From the release zip:

```bash
mkdir -p ~/.conky ~/.cache/conky
cp -r Harbor-conky/harbor-* ~/.conky/
cp Harbor-conky/Harbor ~/.conky/Harbor
chmod +x ~/.conky/Harbor ~/.conky/harbor-*/harbor-*
~/.conky/Harbor start
```

Install from this repository instead:

```bash
mkdir -p ~/.conky ~/.cache/conky
cp -r Harbor/harbor-* ~/.conky/
cp Harbor/Harbor ~/.conky/Harbor
chmod +x ~/.conky/Harbor ~/.conky/harbor-*/harbor-*
~/.conky/Harbor start
```

The widgets expect to live at `~/.conky/harbor-*`, and the group wrapper at `~/.conky/Harbor`. Keep that layout.

Optional wallpaper install: copy `wallpapers/BodhiSail.jpg` and `wallpapers/BodhiSail.edj` into your normal wallpaper folder and select them through Moksha.

## Run

Start the whole set:

```bash
~/.conky/Harbor start
~/.conky/Harbor status
~/.conky/Harbor stop
~/.conky/Harbor restart
```

Start only the data-heavy part first if you prefer:

```bash
~/.conky/harbor-weather/harbor-weather all
~/.conky/harbor-radar/harbor-radar all
~/.conky/Harbor start
```

Individual panels:

```bash
~/.conky/harbor-clock/harbor-clock start
~/.conky/harbor-conditions/harbor-conditions start
~/.conky/harbor-forecast/harbor-forecast start
~/.conky/harbor-nowplaying/harbor-nowplaying start
~/.conky/harbor-sunmoon/harbor-sunmoon start
```

`harbor-radar all` starts Radar, Board, and the AIS fetcher. `harbor-weather all` starts Weather and the weather fetcher. Conditions, Forecast, Board, and Sun/Moon read the shared caches, so start the matching fetcher first unless you use the group wrapper.

## Data sources

- AIS: [Open Waters AIS](https://openwaters.io/ais/) keyless vessel feed. Expect about a one-minute update lag and occasional gaps.
- Weather and marine: [Open-Meteo](https://open-meteo.com/) keyless forecast and marine APIs.
- Alerts and marine products: [National Weather Service](https://www.weather.gov/) keyless APIs.

Default station is Presque Isle, Lake Erie: `42.156, -80.101`. The panels are not navigation instruments; AIS and forecast data can be delayed, incomplete, or wrong. Use official charts and notices to mariners for real navigation.

## Configuration

Window size, position, colours, and fonts live in each panel's rc file. The default layout targets a 1920x1080 desktop; edit `minimum_width`, `minimum_height`, `gap_x`, and `gap_y` to fit yours.

Radar range is `40`, `60`, or `80` nautical miles. Set it in the environment before launching:

```bash
export HARBOR_RADAR_RANGE_NM=80
~/.conky/Harbor restart
```

Station and poll settings are environment variables read by the fetchers:

```bash
export HARBOR_RADAR_NAME="Presque Isle"
export HARBOR_RADAR_LAT=42.156
export HARBOR_RADAR_LON=-80.101
export HARBOR_RADAR_FETCH_NM=85
export HARBOR_RADAR_MAX_AGE_MIN=45
export HARBOR_RADAR_POLL=60

export HARBOR_WEATHER_NAME="Presque Isle"
export HARBOR_WEATHER_LAT=42.156
export HARBOR_WEATHER_LON=-80.101
export HARBOR_WEATHER_ZONES="LEZ149,LEZ169"
export HARBOR_WEATHER_POLL=600
```

Export them in your session or add them to the launcher before starting the fetchers.

Harbor Conditions pages the nearest vessels automatically every eight seconds. Harbor Radar labels vessels by name when they fit, and falls back to a two-digit key when they do not. The same key is shown in the traffic list.

## Caches and logs

- AIS cache: `~/.cache/conky/harbor-radar/status.json`
- Weather cache: `~/.cache/conky/harbor-weather/status.json`
- Now Playing input: `~/.cache/conky/pianobar-widget.status`
- Group log: `~/.cache/conky/harbor-group.log`
- Per-widget logs: inside each `~/.conky/harbor-*/` folder.

If Radar or Conditions is blank, check the AIS cache and fetcher log. If Weather or Forecast is blank, check the weather cache and fetcher log. If Now Playing has no art, confirm `ffmpeg` is installed and the pianobar status bridge is running.

## Rebuilding the release zip

From the repository root:

```bash
Harbor/build-zip.sh
```

Build-only requirements: `rsync` and `zip`. That stages the seven widget folders, the group wrapper, README, screenshot, wallpapers, licence, and attribution into `Harbor/Harbor-conky.zip`.

## Provenance

The Lua/Cairo renderers, layouts, Python fetchers, wrappers, and packaging are original work for this collection. AIS data is credited to Open Waters AIS; weather data to Open-Meteo; alerts and marine products to the US National Weather Service. See the repository-wide [`ATTRIBUTION.md`](https://github.com/wolvrik-v1/conky-configs/blob/main/ATTRIBUTION.md) for wallpaper provenance and licensing notes.

The bundled `BodhiSail` wallpaper and Edje variant were supplied for this collection; the original upstream source has not been verified.
