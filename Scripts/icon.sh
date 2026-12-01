#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/LiteLaser.iconset Assets
xcrun swiftc Sources/Logo.swift Scripts/Icon/main.swift -o build/draw-icon
build/draw-icon
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" Assets/LiteLaser.png --out "build/LiteLaser.iconset/icon_${size}x${size}.png" >/dev/null
    double=$((size*2))
    sips -z "$double" "$double" Assets/LiteLaser.png --out "build/LiteLaser.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns build/LiteLaser.iconset -o Assets/LiteLaser.icns
