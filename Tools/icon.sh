#!/bin/sh
# Requires librsvg only when regenerating the checked-in icon.
set -eu
dir=.build/AppIcon.iconset
mkdir -p "$dir"
# Match Raymarch's 824-point plate on the 1024-point macOS grid.
sed 's/viewBox="0 0 128 128"/viewBox="-15.534 -15.534 159.068 159.068"/' Logo.svg > .build/plate.svg
for size in 16 32 128 256 512; do
  for scale in 1 2; do
    suffix=""
    if [ "$scale" = 2 ]; then suffix="@2x"; fi
    rsvg-convert -w "$((size * scale))" .build/plate.svg -o "$dir/icon_${size}x${size}$suffix.png"
  done
done
iconutil -c icns -o Resources/AppIcon.icns "$dir"
