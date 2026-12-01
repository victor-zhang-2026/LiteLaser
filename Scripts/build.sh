#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="build/LiteLaser.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Assets/LiteLaser.icns "$app/Contents/Resources/"
cp Info.plist "$app/Contents/Info.plist"
xcrun swiftc -swift-version 5 -O -target arm64-apple-macos14.0 Sources/*.swift -o "$app/Contents/MacOS/LiteLaser"
codesign --force --timestamp=none --sign "${LITELASER_SIGN_IDENTITY:--}" "$app"
codesign --verify --strict "$app"
