#!/bin/bash
# Builds Resources/AppIcon.icns from the 1024 px master Resources/AppIcon.png.  Run: ./scripts/make-icon.sh
set -euo pipefail
cd "$(dirname "$0")/.."
SET=build/AppIcon.iconset; rm -rf "$SET"; mkdir -p "$SET"
for px in 16 32 128 256 512; do
  sips -z $px $px Resources/AppIcon.png --out "$SET/icon_${px}x${px}.png" >/dev/null
  sips -z $((px*2)) $((px*2)) Resources/AppIcon.png --out "$SET/icon_${px}x${px}@2x.png" >/dev/null
done
iconutil -c icns "$SET" -o Resources/AppIcon.icns && echo "wrote Resources/AppIcon.icns"
