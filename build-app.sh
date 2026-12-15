#!/bin/bash
# Builds XSnowOnMac.app into ./build. Needs the Xcode Command Line Tools
# (install them with: xcode-select --install).
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release

APP="build/XSnowOnMac.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/XSnowOnMac" "$APP/Contents/MacOS/XSnowOnMac"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>XSnowOnMac</string>
    <key>CFBundleDisplayName</key><string>XSnowOnMac</string>
    <key>CFBundleIdentifier</key><string>com.github.jastill.xsnowonmac</string>
    <key>CFBundleExecutable</key><string>XSnowOnMac</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

# Ad-hoc signature so macOS is happy to launch the locally built app.
codesign --force --sign - "$APP" >/dev/null 2>&1 || true

echo "Built $APP"
echo "Run it with:  open $APP"
