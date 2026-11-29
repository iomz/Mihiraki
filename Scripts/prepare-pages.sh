#!/bin/sh
# Stages the gh-pages payload (appcast.xml and .nojekyll) in build/pages/VERSION.
# Commits, pushes and publishes nothing.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ROOT/Resources/Info.plist")
RELEASE="$ROOT/build/releases/$VERSION"
OUT="$ROOT/build/pages/$VERSION"
if [ -e "$OUT" ]; then
  echo "Refusing to overwrite $OUT." >&2
  exit 1
fi
"$ROOT/Scripts/test-distribution.sh" "$RELEASE/Mihiraki.app" "$RELEASE/appcast.xml" "$ROOT/build/update-archives"
mkdir -p "$OUT"
cp "$RELEASE/appcast.xml" "$OUT/appcast.xml"
touch "$OUT/.nojekyll"
echo "Pages payload prepared at $OUT."
