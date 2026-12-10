#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"
APP="$(pwd)/build/Centerline.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Centerline" "$APP/Contents/MacOS/Centerline"
cp scripts/Info.plist "$APP/Contents/Info.plist"
ditto Sources/PrompterCore/Resources "$APP/Contents/Resources/PrompterResources"
for folder in Localization/*.lproj; do ditto "$folder" "$APP/Contents/Resources/$(basename "$folder")"; done
swift scripts/make-icon.swift "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - --identifier dev.hyeongjun.centerline "$APP"
codesign --verify --deep --strict "$APP"
printf 'Built: %s\n' "$APP"
