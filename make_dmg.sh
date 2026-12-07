#!/bin/bash
#
# Build a drag-to-Applications DMG.
#
set -euo pipefail

cd "$(dirname "$0")"

APP_NAME="TopStickies"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)"
STAGE="dist/.dmg-stage"
DMG="dist/${APP_NAME}-${VERSION}.dmg"

./build.sh release

echo "==> Staging DMG…"
rm -rf "$STAGE"
mkdir -p "$STAGE"
ditto "dist/${APP_NAME}.app" "$STAGE/${APP_NAME}.app"
ln -s /Applications "$STAGE/Applications"

rm -f "$DMG"

# Use a fresh temporary directory; stale files in TMPDIR can confuse hdiutil.
HDI_TMP="$PWD/.cache/tmp-hdiutil"
rm -rf "$HDI_TMP"
mkdir -p "$HDI_TMP"
export TMPDIR="$HDI_TMP"
HDI_LOG="$PWD/.cache/hdiutil.log"

if hdiutil create \
    -volname "$APP_NAME" \
    -srcfolder "$STAGE" \
    -ov \
    -format UDZO \
    "$DMG" >"$HDI_LOG" 2>&1; then
    rm -rf "$STAGE"
    echo "==> Done: $DMG"
    exit 0
fi

# Some restricted environments disallow disk-image creation. Show the reason,
# then fall back to a zip that keeps the .app bundle intact.
rm -f "$DMG"
echo "==> hdiutil could not create a DMG:"
tail -n 8 "$HDI_LOG" | sed 's/^/    /'
rm -rf "$STAGE"
ZIP="dist/${APP_NAME}-${VERSION}.zip"
rm -f "$ZIP"
ditto -c -k --sequesterRsrc --keepParent "dist/${APP_NAME}.app" "$ZIP"
echo "==> Falling back to zip: $ZIP"
