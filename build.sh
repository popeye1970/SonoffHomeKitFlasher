#!/bin/bash
# Builds «Sonoff HomeKit Flasher.app» (Intel + Apple Silicon) в папку build/
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="Sonoff HomeKit Flasher"
VERSION="1.1.0"
EXE="SonoffHomeKitFlasher"

echo "→ Сборка…"
if swift build -c release --arch arm64 --arch x86_64 >/dev/null 2>&1; then
    BIN_DIR=$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)
else
    echo "  (универсальная сборка не удалась, собираю под этот Mac)"
    swift build -c release
    BIN_DIR=$(swift build -c release --show-bin-path)
fi

APP="build/$APP_NAME.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/$EXE" "$APP/Contents/MacOS/$EXE"
cp AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp Pinouts/*.jpg "$APP/Contents/Resources/" 2>/dev/null || true

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>$APP_NAME</string>
    <key>CFBundleDisplayName</key><string>$APP_NAME</string>
    <key>CFBundleIdentifier</key><string>io.github.sonoff-homekit-flasher</string>
    <key>CFBundleExecutable</key><string>$EXE</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSLocalNetworkUsageDescription</key><string>Sends your Wi-Fi settings to the freshly flashed Sonoff over its setup network.</string>
</dict>
</plist>
PLIST

touch "$APP"
codesign --force --sign - "$APP" >/dev/null 2>&1 || true
# архив для релиза на GitHub
ZIP="build/SonoffHomeKitFlasher-$VERSION.zip"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
echo "✓ Done: $(pwd)/$APP"
echo "✓ Release archive: $(pwd)/$ZIP"
open -R "$APP"
