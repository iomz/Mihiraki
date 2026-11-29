#!/bin/sh
# Verifies a built Mihiraki.app: signatures, metadata, bundle contents and the
# Sparkle setup. With a feed and an archive folder, also verifies every
# appcast enclosure against the bundled public key.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
APP=${1:-"$ROOT/build/Mihiraki.app"}
codesign --verify --deep --strict "$APP"
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
for NESTED in "$SPARKLE/Versions/B/Autoupdate" "$SPARKLE/Versions/B/Updater.app" \
  "$SPARKLE/Versions/B/XPCServices/Downloader.xpc" \
  "$SPARKLE/Versions/B/XPCServices/Installer.xpc" "$SPARKLE"; do
  codesign --verify --strict "$NESTED"
done
test "$(lipo -archs "$APP/Contents/MacOS/Mihiraki")" = arm64
otool -L "$APP/Contents/MacOS/Mihiraki" | grep -q '@rpath/Sparkle.framework/Versions/B/Sparkle'
mkdir -p "$ROOT/build/tests"
swiftc "$ROOT/Tests/ReleaseChecks/DistributionChecks.swift" -o "$ROOT/build/tests/distribution-checks"
"$ROOT/build/tests/distribution-checks" "$ROOT/Resources/Info.plist" "$APP" "${2:-}" "${3:-}"
# Exits before the event loop, so no book opens and no update request is sent.
# The argument-domain overrides do not persist.
"$APP/Contents/MacOS/Mihiraki" --distribution-check -SUEnableAutomaticChecks NO -SUScheduledCheckInterval 86400
"$APP/Contents/MacOS/Mihiraki" --distribution-check -SUEnableAutomaticChecks YES -SUScheduledCheckInterval 86400
