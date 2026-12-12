#!/usr/bin/env bash
set -euo pipefail

BASE="${1:-$HOME/.conky}"
CACHE="$HOME/.cache/conky"

mkdir -p "$CACHE/mars-sky" "$CACHE/mars-weather" "$CACHE/mars-perseverance" "$CACHE/mars-camera"

pkill -f "mars-sky/compute_sky.py" 2>/dev/null || true
pkill -f "mars-weather/fetch_weather.py" 2>/dev/null || true
pkill -f "mars-perseverance/fetch_perseverance.py" 2>/dev/null || true
pkill -f "mars-camera/fetch_camera.py" 2>/dev/null || true

python3 "$BASE/mars-sky/compute_sky.py" >> "$BASE/mars-sky/fetcher.log" 2>&1 &
python3 "$BASE/mars-weather/fetch_weather.py" >> "$BASE/mars-weather/fetcher.log" 2>&1 &
python3 "$BASE/mars-perseverance/fetch_perseverance.py" >> "$BASE/mars-perseverance/fetcher.log" 2>&1 &
python3 "$BASE/mars-camera/fetch_camera.py" >> "$BASE/mars-camera/fetcher.log" 2>&1 &

sleep 0.5

for cfg in \
  "$BASE/mars-clock/bodhi_mars_clock.conf" \
  "$BASE/mars-earth-clock/bodhi_earth_clock.conf" \
  "$BASE/mars-sol/Mars Sol" \
  "$BASE/mars-weather/Mars Weather" \
  "$BASE/mars-sky/Mars Sky" \
  "$BASE/mars-perseverance/Mars Perseverance" \
  "$BASE/mars-camera/Mars Camera" \
  "$BASE/mars-comms/Mars Comms" \
  "$BASE/mars-pianobar/bodhi_mars_pianobar.conf"
do
  pkill -f "conky .*${cfg##*/}" 2>/dev/null || true
  conky -c "$cfg" >/dev/null 2>&1 &
done
