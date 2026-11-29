#!/bin/sh
# Proves the login Keychain holds the private key matching the SUPublicEDKey of
# a trusted app by signing a random challenge. Lookup only: never creates,
# replaces or exports a key.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
[ "$#" -eq 1 ] || { echo "Usage: $0 trusted.app" >&2; exit 1; }
INFO="$1/Contents/Info.plist"
TOOLS="$ROOT/.build/artifacts/sparkle/Sparkle/bin"
ACCOUNT=io.github.iomz.Mihiraki
codesign --verify --deep --strict "$1"
PUBLIC_KEY=$("$TOOLS/generate_keys" --account "$ACCOUNT" -p)
EMBEDDED_KEY=$(/usr/libexec/PlistBuddy -c 'Print :SUPublicEDKey' "$INFO")
if [ "$PUBLIC_KEY" != "$EMBEDDED_KEY" ]; then
  echo "Keychain public key does not match the trusted app. Stop; do not replace or rotate keys." >&2
  exit 1
fi
umask 077
WORK=$(mktemp -d "${TMPDIR:-/tmp}/Mihiraki-sparkle-proof.XXXXXX")
trap 'rm -rf "$WORK"' EXIT HUP INT TERM
# Only a random challenge and its public signature are written to disk.
dd if=/dev/urandom of="$WORK/challenge.bin" bs=32 count=1 2>/dev/null
"$TOOLS/sign_update" --account "$ACCOUNT" -p "$WORK/challenge.bin" > "$WORK/signature.txt"
swift "$ROOT/Scripts/verify-sparkle-signature.swift" "$INFO" "$WORK/challenge.bin" "$WORK/signature.txt"
