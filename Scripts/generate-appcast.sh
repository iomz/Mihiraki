#!/bin/sh
# Signs the release DMG and writes build/releases/VERSION/appcast.xml.
# Pass the published appcast.xml to keep earlier releases in the feed.
# Publishes nothing.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ROOT/Resources/Info.plist")
RELEASE="$ROOT/build/releases/$VERSION"
APP="$RELEASE/Mihiraki.app"
DMG="$RELEASE/Mihiraki-$VERSION-arm64.dmg"
OUT="$RELEASE/appcast.xml"
ARCHIVES="$ROOT/build/update-archives"
TOOLS="$ROOT/.build/artifacts/sparkle/Sparkle/bin"
ACCOUNT=io.github.iomz.Mihiraki
PREVIOUS=${1:-}
if [ -n "$PREVIOUS" ]; then
  swift "$ROOT/Scripts/check-feed-identity.swift" "$PREVIOUS"
fi
test -f "$DMG"
test -d "$APP"
if [ -e "$OUT" ]; then
  echo "Refusing to overwrite $OUT." >&2
  exit 1
fi
# Lookup only: a missing key fails; nothing is generated.
PUBLIC_KEY=$("$TOOLS/generate_keys" --account "$ACCOUNT" -p)
EMBEDDED_KEY=$(/usr/libexec/PlistBuddy -c 'Print :SUPublicEDKey' "$APP/Contents/Info.plist")
if [ "$PUBLIC_KEY" != "$EMBEDDED_KEY" ]; then
  echo "Keychain public key differs from the bundled SUPublicEDKey; refusing to sign." >&2
  exit 1
fi
WORK=$(mktemp -d "${TMPDIR:-/tmp}/Mihiraki-appcast.XXXXXX")
trap 'rm -rf "$WORK"' EXIT HUP INT TERM
ditto "$DMG" "$WORK/$(basename "$DMG")"
# Sign only the current archive so the URL prefix cannot rewrite earlier
# release URLs, then append the earlier items without touching their signatures.
"$TOOLS/generate_appcast" --account "$ACCOUNT" \
  --download-url-prefix "https://github.com/iomz/Mihiraki/releases/download/v$VERSION/" \
  --maximum-deltas 0 --maximum-versions 0 "$WORK"
if [ -n "$PREVIOUS" ]; then
  swift "$ROOT/Scripts/merge-appcast.swift" "$WORK/appcast.xml" "$PREVIOUS"
fi
mkdir -p "$ARCHIVES"
if [ -f "$ARCHIVES/$(basename "$DMG")" ]; then
  cmp "$DMG" "$ARCHIVES/$(basename "$DMG")"
else
  cp -n "$DMG" "$ARCHIVES/$(basename "$DMG")"
fi
"$ROOT/Scripts/test-distribution.sh" "$APP" "$WORK/appcast.xml" "$ARCHIVES"
cp -n "$WORK/appcast.xml" "$OUT"
cmp "$WORK/appcast.xml" "$OUT"
echo "Prepared $OUT (not published)."
