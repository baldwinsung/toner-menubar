#!/bin/bash
set -euo pipefail

APP_NAME="MacTonerMenuBar"        # .app and process name
PRODUCT="SimpleTonerBar"          # SwiftPM product (unchanged)
OLD_APP="SimpleTonerBar"          # .app name before 2026-11-18
BUNDLE_ID="com.baldwinsung.SimpleTonerBar"
DEST="/Applications/${APP_NAME}.app"

echo "Building ${APP_NAME}..."
swift build -c release

BINARY=".build/release/${PRODUCT}"
if [ ! -f "$BINARY" ]; then
    echo "Error: Build failed, binary not found at ${BINARY}"
    exit 1
fi

echo "Creating app bundle..."
STAGING="/tmp/${APP_NAME}.app"
rm -rf "$STAGING"

mkdir -p "$STAGING/Contents/MacOS"
mkdir -p "$STAGING/Contents/Resources"

cp "$BINARY" "$STAGING/Contents/MacOS/${APP_NAME}"

cat > "$STAGING/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>MacTonerMenuBar</string>
    <key>CFBundleDisplayName</key>
    <string>MacTonerMenuBar</string>
    <key>CFBundleIdentifier</key>
    <string>com.baldwinsung.SimpleTonerBar</string>
    <key>CFBundleVersion</key>
    <string>1.0</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleExecutable</key>
    <string>MacTonerMenuBar</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

echo "Installing to ${DEST}..."
# /Applications is group-writable by admin on stock macOS, so sudo is usually
# unnecessary -- and it fails outright in a shell with no TTY for the password
# prompt. Escalate only if the plain copy is actually refused.
if ditto "$STAGING" "$DEST" 2>/dev/null; then
    echo "Installed without sudo."
else
    echo "Plain copy refused, retrying with sudo..."
    sudo ditto "$STAGING" "$DEST"
fi
rm -rf "$STAGING"

if [ -d "/Applications/${OLD_APP}.app" ]; then
    echo "Removing the old /Applications/${OLD_APP}.app..."
    osascript -e "quit app \"${OLD_APP}\"" 2>/dev/null || true
    rm -rf "/Applications/${OLD_APP}.app" 2>/dev/null || sudo rm -rf "/Applications/${OLD_APP}.app"
fi

echo "Done. ${APP_NAME} installed to ${DEST}"
echo "You can launch it from Applications or run: open '${DEST}'"
