#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="$PWD/Marsul.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" Marsul.iconset
cp Info.plist "$app/Contents"
cp Monitor.js "$app/Contents/Resources"
xcrun swiftc -swift-version 5 -target "$(uname -m)-apple-macosx15.0" -O main.swift Window.swift BadgeGate.swift -o "$app/Contents/MacOS/Marsul"
xcrun swift Icon.swift
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"

