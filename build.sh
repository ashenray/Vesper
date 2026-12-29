#!/bin/zsh
set -euo pipefail
setopt NULL_GLOB

PROJ="$(cd "$(dirname "$0")" && pwd)"
APP="$PROJ/Vesper.app"
TMP_BIN_DIR="$PROJ/.build_tmp"

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$TMP_BIN_DIR"
cp "$PROJ/Info.plist" "$APP/Contents/Info.plist"
cp "$PROJ/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$APP/Contents/Resources"/*.lproj
cp -R "$PROJ/Resources"/*.lproj "$APP/Contents/Resources/"

SOURCES=(
  "$PROJ/Sources/Localization.swift"
  "$PROJ/Sources/AmbientLightSensor.swift"
  "$PROJ/Sources/DDCManager.swift"
  "$PROJ/Sources/DisplayController.swift"
  "$PROJ/Sources/HUDWindow.swift"
  "$PROJ/Sources/HotKeyManager.swift"
  "$PROJ/Sources/UpdateChecker.swift"
  "$PROJ/Sources/VesperApp.swift"
)

COMMON_FLAGS=(
  -O -parse-as-library
  -framework AppKit
  -framework SwiftUI
  -framework IOKit
  -framework CoreGraphics
  -framework Carbon
)

echo "Building arm64 (Apple Silicon, macOS 12+)..."
swiftc "${COMMON_FLAGS[@]}" -target arm64-apple-macos12.0 "${SOURCES[@]}" -o "$TMP_BIN_DIR/Vesper-arm64"

echo "Building x86_64 (Intel Mac, macOS 12+)..."
swiftc "${COMMON_FLAGS[@]}" -target x86_64-apple-macos12.0 "${SOURCES[@]}" -o "$TMP_BIN_DIR/Vesper-x86_64"

echo "Merging Universal Binary..."
xcrun lipo -create "$TMP_BIN_DIR/Vesper-arm64" "$TMP_BIN_DIR/Vesper-x86_64" -output "$APP/Contents/MacOS/Vesper"
rm -rf "$TMP_BIN_DIR"

codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict "$APP"
xcrun lipo -info "$APP/Contents/MacOS/Vesper"
echo "UNIVERSAL MAC BUILD OK: $APP"
