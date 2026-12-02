#!/bin/bash
# Builds the native HiveMac.app into swift/build/ (signed ad hoc). It does NOT install anything,
# so it never touches /Applications.
# Usage: swift/scripts/make-app.sh
#        HIVEMAC_NO_UPDATES=1 swift/scripts/make-app.sh   builds a copy that can never go online
#        (no update check, and the setting to turn it on is disabled)
set -euo pipefail
cd "$(dirname "$0")/.."
REPO="$(cd .. && pwd)"

APP_NAME="HiveMac"
BUNDLE_ID="app.hivemac.native"      # 
VERSION="$(tr -d '[:space:]' < "$REPO/VERSION")"
APP="build/${APP_NAME}.app"
RES="$APP/Contents/Resources"

swift build -c release --product HiveMac
BIN="$(swift build -c release --show-bin-path)/HiveMac"

rm -rf "$APP" "build/${APP_NAME}.iconset"
mkdir -p "$APP/Contents/MacOS" "$RES/paths"
cp "$BIN" "$APP/Contents/MacOS/${APP_NAME}"

# Natro's routes and the default settings ship inside the app.
rsync -a "$REPO/config/paths/natro/" "$RES/paths/"
mkdir -p "$RES/images" && rsync -a "$REPO/config/images/natro/" "$RES/images/"
mkdir -p "$RES/hud" && rsync -a "$REPO/config/images/hud/" "$RES/hud/"
cp "$REPO/config/quests.json" "$RES/quests.json"
cp "$REPO/config/default_config.json" "$RES/default_config.json"

# Icon: the HiveMac honeycomb.
swift "$REPO/scripts/make-icon.swift" "build/${APP_NAME}.iconset"
iconutil -c icns "build/${APP_NAME}.iconset" -o "$RES/${APP_NAME}.icns"
rm -rf "build/${APP_NAME}.iconset"

# The updater copies this out and runs it after HiveMac quits, to swap in a new version.
cp scripts/update-helper.sh "$RES/update-helper.sh"

NO_UPDATES_KEY=""
[ "${HIVEMAC_NO_UPDATES:-}" = "1" ] && NO_UPDATES_KEY="<key>HiveMacDisableUpdates</key><true/>"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key><string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
    <key>CFBundleExecutable</key><string>${APP_NAME}</string>
    <key>CFBundleIconFile</key><string>${APP_NAME}</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>${VERSION}</string>
    <key>CFBundleVersion</key><string>${VERSION}</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>NSHighResolutionCapable</key><true/>
    ${NO_UPDATES_KEY}
    <key>NSHumanReadableCopyright</key><string>MIT licence. Not affiliated with Roblox.</string>
</dict>
</plist>
PLIST

# Sign with a real identity when one is on this Mac (an Apple Development certificate, free with any Apple ID).
# macOS then keeps Screen Recording and Accessibility across rebuilds. Without one, sign ad hoc, and the
# permissions have to be granted again after every build.
# A self-signed certificate named "HiveMac Local Signing" in the login keychain is preferred: it never
# expires for years, and an Apple Development certificate cannot launch this app on a Mac without a profile.
IDENTITY="${HIVEMAC_SIGN_IDENTITY:-$(security find-identity -p codesigning 2>/dev/null | grep -m1 'HiveMac Local Signing' | awk '{print $2}' || true)}"
[ -n "$IDENTITY" ] || IDENTITY="$(security find-identity -p codesigning 2>/dev/null | grep -m1 'Apple Development' | awk '{print $2}' || true)"
if [ -n "$IDENTITY" ]; then
    echo "Signing with identity $IDENTITY"
    codesign --force --sign "$IDENTITY" "$APP"
else
    echo "No Apple Development certificate found: signing ad hoc, so macOS forgets the permissions after each build. Create one free in Xcode (Settings, Accounts) to keep them."
    codesign --force --sign - "$APP"
fi
echo "Built swift/$APP ($(du -sh "$APP" | cut -f1))"
