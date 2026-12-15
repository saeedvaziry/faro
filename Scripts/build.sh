#!/bin/bash
# Usage: Scripts/build.sh          release build, dist/Bar.app (com.usebar.app)
#        Scripts/build.sh debug    local dev build, dist/Bar Dev.app (com.usebar.dev)
set -euo pipefail
cd "$(dirname "$0")/.."
config=${1:-release}
if [[ $config == release ]]; then
    name=Bar identifier=com.usebar.app
else
    name="Bar Dev" identifier=com.usebar.dev
fi
swift build -c "$config" --product Bar
bin=$(swift build -c "$config" --show-bin-path)
app="dist/$name.app"
rm -rf "$app"
mkdir -p "$app/Contents/"{MacOS,Resources}
cp Info.plist "$app/Contents/"
plist="$app/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $identifier" -c "Set :CFBundleName $name" \
    -c "Set :CFBundleDisplayName $name" "$plist"
cp "$bin/Bar" "$app/Contents/MacOS/"
if [[ $config == release ]]; then strip -x "$app/Contents/MacOS/Bar"; fi
cp -R "$bin"/AIUsage_*.bundle Licenses "$app/Contents/Resources/"
swift Scripts/Icon.swift .build/AppIcon.iconset
iconutil -c icns .build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$app"
printf '%s\n' "$PWD/$app"
