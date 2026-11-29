#!/bin/sh
# Signs an assembled Mihiraki.app, embedded Sparkle components first.
# Prefers the sole installed Apple Development identity; MIHIRAKI_SIGNING_IDENTITY
# (a SHA-1 identity hash) selects one when several are installed. With none
# installed, falls back to ad-hoc signing.
set -eu
[ "$#" -eq 1 ] || { echo "Usage: $0 Mihiraki.app" >&2; exit 1; }
APP=$1
BUNDLE_ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")

IDENTITIES=$(security find-identity -v -p codesigning 2>/dev/null || true)
HASHES=$(printf '%s\n' "$IDENTITIES" | awk '/^[[:space:]]*[0-9]+\)/ && /"Apple Development:/ {print tolower($2)}')
COUNT=$(printf '%s\n' "$HASHES" | awk 'NF {count++} END {print count+0}')
SELECTED=$(printf '%s' "${MIHIRAKI_SIGNING_IDENTITY:-}" | tr '[:upper:]' '[:lower:]')
if [ -n "$SELECTED" ]; then
  MATCHES=$(printf '%s\n' "$HASHES" | awk -v selected="$SELECTED" '$0 == selected {count++} END {print count+0}')
  [ "$MATCHES" -eq 1 ] || { echo "MIHIRAKI_SIGNING_IDENTITY must match exactly one installed Apple Development identity." >&2; exit 1; }
  IDENTITY=$SELECTED
elif [ "$COUNT" -eq 1 ]; then
  IDENTITY=$HASHES
elif [ "$COUNT" -eq 0 ]; then
  IDENTITY=-
  echo "note: no Apple Development identity found; signing ad-hoc"
else
  echo "Several Apple Development identities found; set MIHIRAKI_SIGNING_IDENTITY to the SHA-1 of the one to use." >&2
  exit 1
fi

# Inside-out, keeping Sparkle's helper identifiers, entitlements and runtime flags.
# Never sign with --deep.
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
for NESTED in "$SPARKLE/Versions/B/Autoupdate" \
  "$SPARKLE/Versions/B/Updater.app" \
  "$SPARKLE/Versions/B/XPCServices/Downloader.xpc" \
  "$SPARKLE/Versions/B/XPCServices/Installer.xpc" "$SPARKLE"; do
  codesign --force --sign "$IDENTITY" --preserve-metadata=identifier,entitlements,flags "$NESTED"
done
codesign --force --sign "$IDENTITY" --identifier "$BUNDLE_ID" "$APP"
codesign --verify --deep --strict "$APP"
