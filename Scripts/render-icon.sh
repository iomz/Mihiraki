#!/bin/sh
# Renders both icon rasters from Resources/Artwork/AppIcon.svg (needs rsvg-convert,
# from Homebrew's librsvg). Run it after editing the SVG and commit the PNGs.
#   Resources/Artwork/AppIcon.png          1024 px with its own rounded square; becomes AppIcon.icns
#   Resources/AppIcon.icon/Assets/AppIcon.png  full-bleed square (no mask, no rim); macOS 26+
#                                              masks it itself when compiling Assets.car
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SVG="$ROOT/Resources/Artwork/AppIcon.svg"
rsvg-convert -w 1024 -h 1024 "$SVG" -o "$ROOT/Resources/Artwork/AppIcon.png"
mkdir -p "$ROOT/Resources/AppIcon.icon/Assets"
sed -e 's/viewBox="0 0 1024 1024"/viewBox="100 100 824 824"/' \
    -e 's/<g clip-path="url(#squircle)">/<g>/' \
    -e '/id="rim"/d' "$SVG" |
  rsvg-convert -w 1024 -h 1024 -o "$ROOT/Resources/AppIcon.icon/Assets/AppIcon.png"
