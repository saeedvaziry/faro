#!/bin/bash
# Usage: Scripts/build.sh          release build, dist/Faro.app (com.withfaro.app)
#        Scripts/build.sh debug    local dev build, dist/Faro Dev.app (com.withfaro.dev)
#
# Scripts/release.sh sets these for a published build. Without them the app is signed for
# this Mac and doesn't update itself.
#   BAR_VERSION, BAR_BUILD          CFBundleShortVersionString and CFBundleVersion
#   BAR_FEED_URL, BAR_PUBLIC_KEY    the Sparkle appcast and the update key's public half
#   BAR_SIGN_IDENTITY               a Developer ID Application identity: hardened runtime, timestamp
set -euo pipefail
cd "$(dirname "$0")/.."
config=${1:-release}
if [[ $config == release ]]; then
    name=Faro identifier=com.withfaro.app
else
    name="Faro Dev" identifier=com.withfaro.dev
fi
# Bundle.module only finds resources in the build folder, so an app that uses it crashes on every
# Mac but the one that built it. Sources/*/Resources.swift look in Contents/Resources instead.
if grep -rn --include='*.swift' 'Bundle\.module\b' Sources | grep -v '/Resources.swift:'; then
    echo "Use Bundle.app or Bundle.usageCore, not Bundle.module." >&2; exit 1
fi
swift build -c "$config" --product Faro
bin=$(swift build -c "$config" --show-bin-path)
app="dist/$name.app"
rm -rf "$app"
mkdir -p "$app/Contents/"{MacOS,Resources,Frameworks}
cp Info.plist "$app/Contents/"
plist="$app/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $identifier" -c "Set :CFBundleName $name" \
    -c "Set :CFBundleDisplayName $name" "$plist"
[[ -z ${BAR_VERSION:-} ]] || plutil -replace CFBundleShortVersionString -string "$BAR_VERSION" "$plist"
[[ -z ${BAR_BUILD:-} ]] || plutil -replace CFBundleVersion -string "$BAR_BUILD" "$plist"
if [[ -n ${BAR_FEED_URL:-} || -n ${BAR_PUBLIC_KEY:-} ]]; then
    [[ -n ${BAR_FEED_URL:-} && -n ${BAR_PUBLIC_KEY:-} ]] || { echo "BAR_FEED_URL and BAR_PUBLIC_KEY go together." >&2; exit 1; }
    plutil -replace SUFeedURL -string "$BAR_FEED_URL" "$plist"
    plutil -replace SUPublicEDKey -string "$BAR_PUBLIC_KEY" "$plist"
fi
cp "$bin/Faro" "$app/Contents/MacOS/"
if [[ $config == release ]]; then strip -x "$app/Contents/MacOS/Faro"; fi
cp -R "$bin"/AIUsage_*.bundle Licenses "$app/Contents/Resources/"
cp -R "$bin/Sparkle.framework" "$app/Contents/Frameworks/"
install_name_tool -add_rpath @executable_path/../Frameworks "$app/Contents/MacOS/Faro"
swift Scripts/Icon.swift .build/AppIcon.iconset
iconutil -c icns .build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"

identity=${BAR_SIGN_IDENTITY:--}
if [[ $identity == - ]]; then
    # Without the hardened runtime, Sparkle's own signature is enough for it to load.
    codesign --force --sign - "$app"
else
    sign() { codesign --force --sign "$identity" --options runtime --timestamp "$@"; }
    # Inside out, as Sparkle's documentation has it.
    sparkle="$app/Contents/Frameworks/Sparkle.framework/Versions/B"
    sign "$sparkle/XPCServices/Installer.xpc"
    sign --preserve-metadata=entitlements "$sparkle/XPCServices/Downloader.xpc"
    sign "$sparkle/Autoupdate"
    sign "$sparkle/Updater.app"
    sign "$app/Contents/Frameworks/Sparkle.framework"
    sign "$app"
fi
codesign --verify --deep --strict "$app"
printf '%s\n' "$PWD/$app"
