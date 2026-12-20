#!/bin/bash
# Builds Mullion and packs it into dist/Mullion-<version>.dmg: the app and a link to /Applications,
# compressed. Signing follows Config/Signing.local; pass --adhoc to sign ad hoc instead.
#
#   scripts/make-dmg.sh [--adhoc]
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ "${1:-}" == "--adhoc" ]]; then
  export MULLION_SIGN_IDENTITY=-
fi
scripts/build.sh

APP=build/Mullion.app
codesign --verify --strict "$APP"
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
ditto "$APP" "$STAGE/Mullion.app"
ln -s /Applications "$STAGE/Applications"

mkdir -p dist
DMG="dist/Mullion-$VERSION.dmg"
rm -f "$DMG"
hdiutil create -volname "Mullion $VERSION" -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov "$DMG" -quiet
hdiutil verify "$DMG" -quiet
echo "Wrote $DMG ($(du -h "$DMG" | cut -f1))"
shasum -a 256 "$DMG"
