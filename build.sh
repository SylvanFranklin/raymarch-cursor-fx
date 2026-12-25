#!/bin/sh
# Build for this Mac by default, or both architectures with UNIVERSAL=1.
set -eu
cd "$(dirname "$0")"
bundle="Raymarch Cursor FX.app"
app="$bundle/Contents"
exe="raymarch-cursor-fx"
version=$(cat VERSION)
mkdir -p "$app/MacOS" "$app/Resources" .build
cp Resources/Whip.wav Resources/AppIcon.icns "$app/Resources/"
cat > "$app/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>$exe</string>
<key>CFBundleIdentifier</key><string>dev.raymarch.CursorFX</string>
<key>CFBundleDisplayName</key><string>Raymarch: Cursor</string>
<key>CFBundleName</key><string>Raymarch: Cursor</string>
<key>CFBundleIconFile</key><string>AppIcon.icns</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>$version</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleURLTypes</key><array><dict>
<key>CFBundleURLName</key><string>dev.raymarch.CursorFX.effects</string>
<key>CFBundleURLSchemes</key><array>
<string>raymarch-cursor-fx</string>
<string>sylvan-tentacle</string>
</array>
</dict></array>
<key>LSUIElement</key><true/>
<key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST
build_arch() {
  swiftc -O -target "$1-apple-macosx14.0" Sources/*.swift -o ".build/$exe-$1"
}
if [ "${UNIVERSAL:-0}" = 1 ]; then
  build_arch arm64
  build_arch x86_64
  lipo -create ".build/$exe-arm64" ".build/$exe-x86_64" -output "$app/MacOS/$exe"
else
  build_arch "$(uname -m)"
  cp ".build/$exe-$(uname -m)" "$app/MacOS/$exe"
fi
codesign --force --sign "${SIGN_IDENTITY:--}" "$bundle"
codesign --verify --deep --strict "$bundle"
