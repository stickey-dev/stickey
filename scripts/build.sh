#!/bin/bash
# Builds build/SticKey.app.
#   SIGN_IDENTITY  codesigning identity (name or SHA-1). Default: ad-hoc ("-").
#   SIGN_KEYCHAIN  optional keychain that holds that identity.
# With ad-hoc signing macOS forgets the keyboard permission after every rebuild;
# signing with any stable identity (even a self-signed one) keeps it.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${VERSION:-$(cat VERSION)}"
APP=build/SticKey.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -O -swift-version 5 -target "$(uname -m)-apple-macos13.0" \
  Sources/SticKey/*.swift -o "$APP/Contents/MacOS/SticKey"

cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
sed "s/__VERSION__/$VERSION/g" Resources/Info.plist > "$APP/Contents/Info.plist"

ARGS=(--force --options runtime --identifier dev.stickey.SticKey)
[ -n "${SIGN_KEYCHAIN:-}" ] && ARGS+=(--keychain "$SIGN_KEYCHAIN")
codesign "${ARGS[@]}" --sign "${SIGN_IDENTITY:--}" "$APP"
echo "Built $APP ($VERSION, signed with ${SIGN_IDENTITY:-ad-hoc})"
