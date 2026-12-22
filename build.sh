#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
dir=.build/local
mkdir -p "$dir"
version=$(bash scripts/version.sh)
compile() {
    swiftc -swift-version 5 -target "$1-apple-macosx14.0" -O Sources/ChiiRoam/*.swift -o "$dir/ChiiRoam-$1"
}
if [[ "${1:-}" == "--universal" ]]; then
    compile arm64
    compile x86_64
    lipo -create "$dir/ChiiRoam-arm64" "$dir/ChiiRoam-x86_64" -output "$dir/ChiiRoam"
    for cpu in arm64 x86_64; do lipo -archs "$dir/ChiiRoam" | grep -qw "$cpu"; done
else
    arch=$(uname -m)
    compile "$arch"
    cp "$dir/ChiiRoam-$arch" "$dir/ChiiRoam"
fi
app=ChiiRoam.app
mkdir -p "$app/Contents/MacOS"
cp "$dir/ChiiRoam" "$app/Contents/MacOS/"
mkdir -p "$app/Contents/Resources"
cp assets/fonts/* assets/fit.json "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>ChiiRoam</string>
<key>CFBundleName</key><string>ChiiRoam</string>
<key>CFBundleIdentifier</key><string>local.chiiroam.desktop</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>$version</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$app"
codesign --verify --strict "$app"
