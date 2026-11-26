#!/bin/bash
# Builds WordLog.app into ./build. Pass --install to copy it to /Applications and launch it.
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/WordLog.app"

echo "▸ Compiling…"
swift build -c release

if [[ ! -f build/AppIcon.icns ]]; then
  echo "▸ Rendering icon…"
  mkdir -p build/AppIcon.iconset
  swift scripts/make_icon.swift build/icon_1024.png >/dev/null
  for s in 16 32 128 256 512; do
    sips -z $s $s build/icon_1024.png --out "build/AppIcon.iconset/icon_${s}x${s}.png" >/dev/null
    sips -z $((s*2)) $((s*2)) build/icon_1024.png --out "build/AppIcon.iconset/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns build/AppIcon.iconset -o build/AppIcon.icns
fi

echo "▸ Assembling bundle…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/WordLog "$APP/Contents/MacOS/WordLog"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp build/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

echo "▸ Signing (ad-hoc)…"
codesign --force --sign - --timestamp=none "$APP"

echo "✓ Built $APP"

if [[ "${1:-}" == "--install" ]]; then
  pkill -x WordLog 2>/dev/null || true
  rm -rf /Applications/WordLog.app
  cp -R "$APP" /Applications/
  echo "✓ Installed to /Applications/WordLog.app"
  open /Applications/WordLog.app
fi
