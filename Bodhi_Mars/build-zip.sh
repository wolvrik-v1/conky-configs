#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
rm -f Bodhi_Mars/Bodhi_Mars-conky.zip
zip -r Bodhi_Mars/Bodhi_Mars-conky.zip Bodhi_Mars   -x "Bodhi_Mars/build-zip.sh"      "Bodhi_Mars/Bodhi_Mars-conky.zip"      "*/__pycache__/*"      "*.pyc"      "*/conky.log"      "*/fetcher.log"
