#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

APP="build/Halo.app"
DMG="build/Halo.dmg"
STAGING="build/dmg"

[ -d "$APP" ] || ./scripts/build-app.sh

rm -rf "$STAGING" "$DMG"
mkdir -p "$STAGING"
cp -R "$APP" "$STAGING/"
ln -s /Applications "$STAGING/Applications"

hdiutil create -volname "Halo" -srcfolder "$STAGING" -ov -format UDZO "$DMG"
rm -rf "$STAGING"

echo "Built $DMG"
