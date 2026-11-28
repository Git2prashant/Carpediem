#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="$ROOT/build/Stilltime Focus.app"
CONTENTS="$APP/Contents"
RESOURCES="$CONTENTS/Resources"

mkdir -p "$ROOT/.build/ModuleCache" "$ROOT/build"
swiftc -parse-as-library -O -module-cache-path "$ROOT/.build/ModuleCache" -framework SwiftUI -framework AppKit -framework WebKit \
  -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker "$ROOT/Info.plist" \
  "$ROOT/Sources/FocusMeasure/FocusMeasureApp.swift" -o "$ROOT/build/FocusMeasure"
rm -rf "$APP"
mkdir -p "$CONTENTS/MacOS" "$RESOURCES"
ICONSET="$ROOT/build/Stilltime.iconset"
rm -rf "$ICONSET"
swift -module-cache-path "$ROOT/.build/ModuleCache" "$ROOT/make-icon.swift" "$ICONSET"
python3 "$ROOT/make-icns.py" "$ICONSET" "$RESOURCES/AppIcon.icns"
cp "$ROOT/build/FocusMeasure" "$CONTENTS/MacOS/FocusMeasure"
cp "$ROOT/Info.plist" "$CONTENTS/Info.plist"
cp -R "$ROOT/Sources/FocusMeasure/Web" "$RESOURCES/Web"
/usr/libexec/PlistBuddy -c 'Add :CFBundleIconFile string AppIcon' "$CONTENTS/Info.plist"
codesign --force --deep --sign - "$APP"
echo "Built: $APP"
