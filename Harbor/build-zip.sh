#!/bin/bash
set -eu

ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
NAME="Harbor"
STAGE="$(mktemp -d)"
DEST="$STAGE/$NAME-conky"

trap 'rm -rf "$STAGE"' EXIT

mkdir -p "$DEST"

for dir in "$ROOT"/harbor-*; do
    [ -d "$dir" ] || continue
    rsync -a \
        --exclude '*.log' \
        --exclude '__pycache__/' \
        --exclude '*.pyc' \
        "$dir/" "$DEST/$(basename "$dir")/"
done

cp "$ROOT/Harbor" "$DEST/Harbor"
cp "$ROOT/install.sh" "$DEST/install.sh"
cp "$ROOT/README.md" "$DEST/README.md"
cp "$ROOT/screenshot.png" "$DEST/screenshot.png"
cp -a "$ROOT/wallpapers" "$DEST/wallpapers"
cp "$REPO/LICENSE" "$DEST/LICENSE"
cp "$REPO/ATTRIBUTION.md" "$DEST/ATTRIBUTION.md"

rm -f "$ROOT/$NAME-conky.zip"
( cd "$STAGE" && zip -rqX "$ROOT/$NAME-conky.zip" "$NAME-conky" )

echo "built: $ROOT/$NAME-conky.zip"
