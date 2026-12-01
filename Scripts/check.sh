#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
xcrun swiftc -O -target arm64-apple-macos14.0 Sources/{Input,Trail,Overlay}.swift Tests/Core/main.swift -o build/core-check
build/core-check
if [[ "${1:-}" == "--live" ]]; then
    fixture="build/LiveCheck.app/Contents"
    mkdir -p "$fixture/MacOS"
    cp Info.plist "$fixture/Info.plist"
    /usr/libexec/PlistBuddy -c 'Set :CFBundleExecutable LiveCheck' -c 'Set :CFBundleName LiveCheck' \
        -c 'Set :CFBundleIdentifier com.victor.litelaser-livecheck' -c 'Set :LSUIElement false' "$fixture/Info.plist"
    xcrun swiftc -swift-version 6 Tests/Live/main.swift -o "$fixture/MacOS/LiveCheck"
    shift
    "$fixture/MacOS/LiveCheck" "$@"
fi
