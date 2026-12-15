#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
config=${1:-release}
swift build -c "$config" --product ai-usage
bin=$(swift build -c "$config" --show-bin-path)
app=dist/ai-usage.app
rm -rf "$app"
mkdir -p "$app/Contents/"{MacOS,Resources}
cp Info.plist "$app/Contents/"
cp "$bin/ai-usage" "$app/Contents/MacOS/"
if [[ $config == release ]]; then strip -x "$app/Contents/MacOS/ai-usage"; fi
cp -R "$bin"/AIUsage_*.bundle Licenses "$app/Contents/Resources/"
swift Scripts/Icon.swift .build/AppIcon.iconset
iconutil -c icns .build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$app"
printf '%s\n' "$PWD/$app"
