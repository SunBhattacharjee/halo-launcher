#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

CONFIGURATION="${CONFIGURATION:-release}"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
APP="build/Halo.app"

swift build -c "$CONFIGURATION"
BIN_DIR="$(swift build -c "$CONFIGURATION" --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Fonts"
cp "$BIN_DIR/Halo" "$APP/Contents/MacOS/Halo"
cp Support/Info.plist "$APP/Contents/Info.plist"
cp Support/Fonts/*.ttf Support/Fonts/OFL.txt "$APP/Contents/Resources/Fonts/"
./scripts/make-icon.sh Support/AppIcon.png "$APP/Contents/Resources/AppIcon.icns"

codesign --force --options runtime --entitlements Support/Halo.entitlements --sign "$SIGN_IDENTITY" "$APP"
codesign --verify --verbose "$APP"

echo "Built $APP"
