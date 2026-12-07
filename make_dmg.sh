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
mkdir -p "$STAGE" ".cache/tmp"
ditto "dist/${APP_NAME}.app" "$STAGE/${APP_NAME}.app"
ln -s /Applications "$STAGE/Applications"

rm -f "$DMG"
export TMPDIR="$PWD/.cache/tmp"

if hdiutil create \
    -volname "$APP_NAME" \
    -srcfolder "$STAGE" \
    -ov \
    -format UDZO \
    "$DMG" >/dev/null 2>&1; then
    rm -rf "$STAGE"
    echo "==> Done: $DMG"
    exit 0
fi

# Some restricted environments disallow disk-image creation. Fall back to a
# zip that keeps the .app bundle intact.
rm -rf "$STAGE"
ZIP="dist/${APP_NAME}-${VERSION}.zip"
rm -f "$ZIP"
ditto -c -k --sequesterRsrc --keepParent "dist/${APP_NAME}.app" "$ZIP"
echo "==> hdiutil is unavailable here; created zip instead: $ZIP"
