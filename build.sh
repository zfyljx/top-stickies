#!/bin/bash
#
# TopStickies — build script
#
# Builds the SwiftPM executable and assembles a ready-to-run .app bundle in dist/.
# Works with the Xcode Command Line Tools (a full Xcode installation is not required).
#
set -euo pipefail

cd "$(dirname "$0")"

APP_NAME="TopStickies"
CONFIG="${1:-release}"
BUILD_DIR=".build"
DIST_DIR="dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"

# Keep SwiftPM's caches inside the project so the build also works in constrained
# environments (and never depends on a writable ~/Library cache).
export CLANG_MODULE_CACHE_PATH="$PWD/.cache/clang"
mkdir -p ".cache"

echo "==> Building ($CONFIG)…"
swift build \
    -c "$CONFIG" \
    --product "$APP_NAME" \
    --disable-sandbox \
    --cache-path "$PWD/.cache/swiftpm-cache" \
    --config-path "$PWD/.cache/swiftpm-config" \
    --security-path "$PWD/.cache/swiftpm-security"

BIN="$BUILD_DIR/$CONFIG/$APP_NAME"
if [[ ! -x "$BIN" ]]; then
    echo "Build product not found at $BIN" >&2
    exit 1
fi

echo "==> Assembling ${APP_BUNDLE}…"
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$BIN" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "Info.plist" "$APP_BUNDLE/Contents/Info.plist"

if [[ -f "Assets/AppIcon.icns" ]]; then
    cp "Assets/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
fi

printf 'APPL????' > "$APP_BUNDLE/Contents/PkgInfo"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

# Ad-hoc signature keeps macOS happy on Apple Silicon and lets the app run locally.
codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true

echo "==> Done: $APP_BUNDLE"
echo "    open \"$APP_BUNDLE\""
