#!/bin/bash
set -eu

SRC="$(cd "$(dirname "$0")" && pwd)"
DEST="${HOME:?HOME is not set}/.conky"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/conky"
START=1

if [ "${1:-}" = "--no-start" ]; then
    START=0
fi

if ! command -v conky >/dev/null 2>&1; then
    echo "Conky is not installed. Install conky-all first." >&2
    exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
    echo "python3 is not installed. The AIS and weather fetchers need it." >&2
    exit 1
fi

shopt -s nullglob
items=("$SRC"/harbor-*)
if [ "${#items[@]}" -eq 0 ]; then
    echo "No harbor-* folders found next to install.sh." >&2
    exit 1
fi

mkdir -p "$DEST" "$CACHE"
cp -r "${items[@]}" "$DEST/"
cp "$SRC/Harbor" "$DEST/Harbor"
chmod +x "$DEST/Harbor" "$DEST"/harbor-*/harbor-*

echo "Installed Harbor to $DEST"

if [ "$START" -eq 1 ]; then
    "$DEST/Harbor" start
    echo "Check status with: $DEST/Harbor status"
else
    echo "Start with: $DEST/Harbor start"
fi
