#!/bin/sh
# Test the archive using the signed, embedded core and a headless Swift host.
set -eu
cd "$(dirname "$0")/.."
app=$1
zip=$2
shift 2
tmp=$(mktemp -d .build/package.XXXXXX)
trap 'rm -rf "$tmp"' EXIT

ditto -c -k --keepParent "$app" "$tmp/app.zip"
ditto -x -k "$tmp/app.zip" "$tmp"
codesign --verify --deep --strict "$tmp/$app"
plutil -lint "$tmp/$app/Contents/Info.plist"
for resource in Whip.wav AppIcon.icns Blood-LICENSE.txt; do
  cmp "Resources/$resource" "$tmp/$app/Contents/Resources/$resource"
done

Tools/compile.sh "$(uname -m)" .build/blood/universal \
  "@executable_path/$app/Contents/Frameworks" -O "$@" -o "$tmp/check"
"$tmp/check" "$tmp/gallery.png" --gallery
"$tmp/check" "$tmp/scenes" --scenes
cmp .build/gallery.png "$tmp/gallery.png"
for scene in "$tmp"/scenes/*.png; do
  cmp ".build/scenes/${scene##*/}" "$scene"
done
mv "$tmp/app.zip" "$zip"
shasum -a 256 "$zip"
