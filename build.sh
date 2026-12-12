#!/bin/zsh
# Builds Mac-Mic-Mute-AirPods.app into ./dist for Apple Silicon.
set -euo pipefail
cd "$(dirname "$0")"

CONFIG="${CONFIG:-release}"
VERSION="${VERSION:-1.0.0}"
BUILD_NUMBER="${BUILD_NUMBER:-$(date +%Y%m%d%H%M)}"

# Apple Silicon only (arm64).
swift build -c "$CONFIG" --product MacMicMuteAirPods

BINARY=".build/$CONFIG/MacMicMuteAirPods"
[[ -f "$BINARY" ]] || { echo "Build product not found" >&2; exit 1; }

APP=dist/Mac-Mic-Mute-AirPods.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BINARY" "$APP/Contents/MacOS/Mac-Mic-Mute-AirPods"
cp Support/Info.plist "$APP/Contents/Info.plist"
cp Support/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp LICENSE THIRD_PARTY_NOTICES.md "$APP/Contents/Resources/"

/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP/Contents/Info.plist"

if [[ -n "${DISCORD_CLIENT_ID:-}" ]]; then
  /usr/libexec/PlistBuddy -c "Set :DiscordDefaultClientID ${DISCORD_CLIENT_ID}" \
    "$APP/Contents/Info.plist"
fi

printf 'APPL????' > "$APP/Contents/PkgInfo"

# Signing. Priority: explicit SIGN_IDENTITY (e.g. Developer ID for releases),
# then the stable local identity from scripts/setup-signing.sh, then ad-hoc.
# A stable identity keeps the microphone permission across rebuilds.
LOCAL_KEYCHAIN="${SIGN_KEYCHAIN:-$HOME/Library/Keychains/macmicmute-signing.keychain-db}"
LOCAL_ID="Mac-Mic-Mute-AirPods Dev"
IDENTITY="${SIGN_IDENTITY:-}"
KEYCHAIN_ARGS=()
HARDENED=()

# Keychain password: SIGN_KEYCHAIN_PASS wins, then the 0600 file written by
# scripts/setup-signing.sh. There is deliberately no hardcoded default.
SIGN_PASS="${SIGN_KEYCHAIN_PASS:-}"
SIGN_PASS_FILE="${SIGN_KEYCHAIN_PASS_FILE:-$HOME/Library/Keychains/macmicmute-signing.password}"
if [[ -z "$SIGN_PASS" && -f "$SIGN_PASS_FILE" ]]; then
  SIGN_PASS="$(cat "$SIGN_PASS_FILE")"
fi

if [[ -z "$IDENTITY" ]] && security find-identity -p codesigning "$LOCAL_KEYCHAIN" 2>/dev/null | grep -q "$LOCAL_ID"; then
  IDENTITY="$LOCAL_ID"
  KEYCHAIN_ARGS=(--keychain "$LOCAL_KEYCHAIN")
  if [[ -n "$SIGN_PASS" ]]; then
    security unlock-keychain -p "$SIGN_PASS" "$LOCAL_KEYCHAIN" 2>/dev/null || true
  else
    echo "WARNING: signing keychain password not found; run ./scripts/setup-signing.sh once" >&2
  fi
fi

if [[ "$IDENTITY" == Developer\ ID* ]]; then
  HARDENED=(--options runtime --timestamp)
  echo "Signing with $IDENTITY (hardened runtime, notarization-ready)"
elif [[ -n "$IDENTITY" ]]; then
  HARDENED=(--timestamp=none)
  echo "Signing with $IDENTITY"
fi

if [[ -n "$IDENTITY" ]]; then
  codesign --force "${HARDENED[@]}" --sign "$IDENTITY" "${KEYCHAIN_ARGS[@]}" "$APP"
else
  echo "WARNING: no signing identity; using ad-hoc. Gatekeeper will block this on other Macs." >&2
  codesign --force --sign - --timestamp=none "$APP" >/dev/null 2>&1 || codesign --force --sign - "$APP"
fi

echo "Built $APP ($(lipo -archs "$APP/Contents/MacOS/Mac-Mic-Mute-AirPods" 2>/dev/null || echo unknown))"
