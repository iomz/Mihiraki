#!/bin/sh
# Keeps a copy of the built app and packages it as a read-only DMG under
# build/releases/VERSION. Refuses to overwrite an earlier candidate.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ROOT/Resources/Info.plist")
SOURCE=${1:-"$ROOT/build/Mihiraki.app"}
RELEASE="$ROOT/build/releases/$VERSION"
APP="$RELEASE/Mihiraki.app"
OUT="$RELEASE/Mihiraki-$VERSION-arm64.dmg"
for EXISTING in "$APP" "$OUT"; do
  if [ -e "$EXISTING" ]; then
    echo "Refusing to overwrite $EXISTING. Move the previous candidate aside first." >&2
    exit 1
  fi
done
"$ROOT/Scripts/test-distribution.sh" "$SOURCE"
APP_VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$SOURCE/Contents/Info.plist")
test "$APP_VERSION" = "$VERSION"
mkdir -p "$RELEASE"
ditto "$SOURCE" "$APP"
WORK=$(mktemp -d "${TMPDIR:-/tmp}/Mihiraki-dmg.XXXXXX")
trap 'rm -rf "$WORK"' EXIT HUP INT TERM
mkdir "$WORK/staging"
ditto "$APP" "$WORK/staging/Mihiraki.app"
ln -s /Applications "$WORK/staging/Applications"
hdiutil create -volname "Mihiraki $VERSION" -srcfolder "$WORK/staging" \
  -format UDZO -fs HFS+ "$WORK/candidate.dmg"
hdiutil verify "$WORK/candidate.dmg"
# -n never replaces an existing file.
cp -n "$WORK/candidate.dmg" "$OUT"
cmp "$WORK/candidate.dmg" "$OUT"
echo "Packaged $OUT"
