#!/bin/sh
set -eu
cd "$(dirname "$0")"
app=Tentacle.app/Contents
mkdir -p "$app/MacOS" "$app/Resources"
if [ -f Resources/Whip.wav ]; then
  cp Resources/Whip.wav "$app/Resources/"
else
  rm -f "$app/Resources/Whip.wav"
fi
cat > "$app/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Tentacle</string>
<key>CFBundleIdentifier</key><string>local.sylvan.Tentacle</string>
<key>CFBundleName</key><string>Tentacle</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleURLTypes</key><array><dict>
<key>CFBundleURLName</key><string>local.sylvan.Tentacle.effects</string>
<key>CFBundleURLSchemes</key><array><string>sylvan-tentacle</string></array>
</dict></array>
<key>LSUIElement</key><true/>
<key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST
swiftc -O -target "$(uname -m)-apple-macosx14.0" Sources/*.swift -o "$app/MacOS/Tentacle"
codesign --force --sign - Tentacle.app
