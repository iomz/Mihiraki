#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
mkdir -p "$ROOT/build/tests"
swiftc "$ROOT/Sources/Mihiraki/AboutInformation.swift" "$ROOT/Tests/ReleaseChecks/AboutChecks.swift" \
  -o "$ROOT/build/tests/about-checks"
"$ROOT/build/tests/about-checks"
