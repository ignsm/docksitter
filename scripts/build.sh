#!/bin/sh
# Builds build/DockSitter.app. Set SIGN_IDENTITY to keep the Accessibility permission between builds.
set -eu
cd "$(dirname "$0")/.."

app="build/DockSitter.app"
contents="$app/Contents"

swift build -c release
mkdir -p "$contents/MacOS" "$contents/Resources"
cp "$(swift build -c release --show-bin-path)/DockSitter" "$contents/MacOS/DockSitter"
cp Resources/Info.plist "$contents/Info.plist"
cp -R Resources/*.lproj Resources/AppIcon.icns Resources/MenuBarIconTemplate.svg "$contents/Resources/"
codesign --force --options runtime --sign "${SIGN_IDENTITY:--}" "$app"
echo "$app"
