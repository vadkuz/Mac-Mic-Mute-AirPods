#!/bin/zsh
# Builds a distributable .dmg (and .zip) with a SHA-256 checksum.
#
# Optional notarization: set NOTARY_PROFILE to a notarytool keychain profile
# (created once with `xcrun notarytool store-credentials`). Also set
# SIGN_IDENTITY="Developer ID Application: ..." so the app is signed correctly.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${VERSION:-$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Support/Info.plist)}"
APP=dist/Mac-Mic-Mute-AirPods.app
NAME="Mac-Mic-Mute-AirPods-$VERSION"
DMG="dist/$NAME.dmg"

./build.sh

# The DMG is built from the signed app, so notarize before packing.
if [[ -n "${NOTARY_PROFILE:-}" ]]; then
  echo "Notarizing the app…"
  ditto -c -k --keepParent "$APP" "dist/$NAME.zip"
  xcrun notarytool submit "dist/$NAME.zip" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$APP"
  rm -f "dist/$NAME.zip"
fi

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

rm -f "$DMG"
hdiutil create -volname "Mac-Mic-Mute-AirPods" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null

if [[ -n "${NOTARY_PROFILE:-}" ]]; then
  echo "Notarizing the DMG…"
  xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$DMG"
fi

shasum -a 256 "$DMG" | tee "$DMG.sha256"
echo "Packaged $DMG"
