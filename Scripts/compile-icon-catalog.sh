#!/bin/sh
# Compiles Assets.car from Resources/AppIcon.icon (icon.json plus its full-bleed
# Assets/AppIcon.png, which the system masks to its own rounded square).
# macOS 26+ Finder may show a legacy-only ICNS inside a gray container; the
# compiled catalog avoids that. Needs actool, which ships only with full Xcode.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
[ "$#" -eq 1 ] || { echo "Usage: $0 output/Assets.car" >&2; exit 1; }
OUT=$1
# Leave the global toolchain selection alone; point only this process at Xcode.
if ! xcrun --find actool >/dev/null 2>&1 && [ -z "${DEVELOPER_DIR:-}" ]; then
  DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
  export DEVELOPER_DIR
fi
xcrun --find actool >/dev/null
WORK=$(mktemp -d "${TMPDIR:-/tmp}/Mihiraki-icon.XXXXXX")
trap 'rm -rf "$WORK"' EXIT HUP INT TERM
mkdir -p "$WORK/compiled" "$(dirname -- "$OUT")"
xcrun actool "$ROOT/Resources/AppIcon.icon" --app-icon AppIcon \
  --compile "$WORK/compiled" --output-partial-info-plist "$WORK/generated.plist" \
  --minimum-deployment-target 15.0 --platform macosx --target-device mac >/dev/null
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconName' "$WORK/generated.plist")" = AppIcon
cp "$WORK/compiled/Assets.car" "$OUT"
