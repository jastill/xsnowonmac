#!/bin/bash
# Builds XSnowOnMac.app into ./build. Needs the Xcode Command Line Tools
# (install them with: xcode-select --install).
set -euo pipefail
cd "$(dirname "$0")"

# Optional settings, used by the release workflow:
#   VERSION=1.2.0      version shown in Finder and About (default 1.0)
#   BUILD_NUMBER=42    internal build number (default 1)
#   UNIVERSAL=1        build one binary for both Apple silicon and Intel
VERSION="${VERSION:-1.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"

BUILD_ARGS=(-c release)
if [[ "${UNIVERSAL:-0}" == "1" ]]; then
    BUILD_ARGS+=(--arch arm64 --arch x86_64)
fi

swift build "${BUILD_ARGS[@]}"

APP="build/XSnowOnMac.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build "${BUILD_ARGS[@]}" --show-bin-path)/XSnowOnMac" "$APP/Contents/MacOS/XSnowOnMac"
# App icon (drawn in Icon/AppIcon.svg; rebuild with: python3 Icon/make-icns.py)
cp Icon/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>XSnowOnMac</string>
    <key>CFBundleDisplayName</key><string>XSnowOnMac</string>
    <key>CFBundleIdentifier</key><string>com.github.jastill.xsnowonmac</string>
    <key>CFBundleExecutable</key><string>XSnowOnMac</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>${VERSION}</string>
    <key>CFBundleVersion</key><string>${BUILD_NUMBER}</string>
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
