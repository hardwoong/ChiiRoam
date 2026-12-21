#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash build.sh --universal
mkdir -p dist
work=$(mktemp -d "$PWD/.build/dmg.XXXXXX")
trap 'rm -rf "$work"' EXIT
stage="$work/root"
mkdir "$stage"
ditto ChiiRoam.app "$stage/ChiiRoam.app"
ln -s /Applications "$stage/Applications"
codesign --verify --strict --all-architectures "$stage/ChiiRoam.app"
hdiutil makehybrid -hfs -hfs-volume-name ChiiRoam -o "$work/raw.dmg" "$stage"
hdiutil convert "$work/raw.dmg" -format UDZO -o "$work/ChiiRoam.dmg"
hdiutil verify "$work/ChiiRoam.dmg"
mv "$work/ChiiRoam.dmg" dist/
