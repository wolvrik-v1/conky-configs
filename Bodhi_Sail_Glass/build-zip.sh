#!/bin/bash
set -eu

ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
NAME="Bodhi_Sail_Glass"
STAGE="$(mktemp -d)"
DEST="$STAGE/$NAME-conky"

trap 'rm -rf "$STAGE"' EXIT

mkdir -p "$DEST/$NAME"

rsync -a \
    --exclude '*.log' \
    --exclude '__pycache__/' \
    --exclude '*.pyc' \
    --exclude '*.zip' \
    --exclude 'build-zip.sh' \
    "$ROOT/" "$DEST/$NAME/"

cp "$REPO/LICENSE" "$DEST/LICENSE"
cp "$REPO/ATTRIBUTION.md" "$DEST/ATTRIBUTION.md"

rm -f "$ROOT/$NAME-conky.zip"
( cd "$STAGE" && zip -rqX "$ROOT/$NAME-conky.zip" "$NAME-conky" )

echo "built: $ROOT/$NAME-conky.zip"
