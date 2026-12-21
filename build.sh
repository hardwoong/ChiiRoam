#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
dir=.build/local
mkdir -p "$dir"
swiftc -swift-version 5 -target "$(uname -m)-apple-macosx14.0" -O Sources/ChiiRoam/*.swift -o "$dir/ChiiRoam"
app=ChiiRoam.app
mkdir -p "$app/Contents/MacOS"
cp "$dir/ChiiRoam" "$app/Contents/MacOS/"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>ChiiRoam</string>
<key>CFBundleName</key><string>ChiiRoam</string>
<key>CFBundleIdentifier</key><string>local.chiiroam.desktop</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$app"
codesign --verify --strict "$app"
