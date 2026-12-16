#!/bin/bash
# Builds Faro the way it is published and packs it into dist/Faro-<version>.dmg.
#   Scripts/release.sh --version <X.Y.Z or X.Y.Z-beta.N> [--build-number <n>]
#                      [--feed-url <url> --public-key <key>] [--identity <Developer ID>]
#
# The build number defaults to the commit count. Without --identity the app is signed for this
# Mac only. Notarizing is the workflow's job (.github/workflows/build-release.yml).
set -euo pipefail
cd "$(dirname "$0")/.."
usage="Usage: Scripts/release.sh --version <X.Y.Z or X.Y.Z-beta.N> [--build-number <n>] [--feed-url <url> --public-key <key>] [--identity <name>]"
version="" build="" feed="" key="" identity=-
while (( $# )); do
    case $1 in
        --version) version=${2:?}; shift 2 ;;
        --build-number) build=${2:?}; shift 2 ;;
        --feed-url) feed=${2:?}; shift 2 ;;
        --public-key) key=${2:?}; shift 2 ;;
        --identity) identity=${2:?}; shift 2 ;;
        *) echo "$usage" >&2; exit 1 ;;
    esac
done
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-beta\.[0-9]+)?$ ]] || { echo "$usage" >&2; exit 1; }
build=${build:-$(git rev-list --count HEAD)}

BAR_VERSION=$version BAR_BUILD=$build BAR_FEED_URL=$feed BAR_PUBLIC_KEY=$key BAR_SIGN_IDENTITY=$identity \
    Scripts/build.sh release > /dev/null
app=dist/Faro.app
image=dist/Faro-$version.dmg
rm -f "$image"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT

if command -v create-dmg > /dev/null; then
    # create-dmg (npm) names the image itself and tries to sign it; signing is done below.
    create-dmg --overwrite "$app" "$stage" > /dev/null 2>&1 || true
    made=("$stage"/*.dmg)
    [[ -f ${made[0]} ]] || { echo "create-dmg made no disk image." >&2; exit 1; }
    mv "${made[0]}" "$image"
else
    mkdir "$stage/Faro"
    cp -R "$app" "$stage/Faro/"
    ln -s /Applications "$stage/Faro/Applications"
    hdiutil create -quiet -volname Faro -srcfolder "$stage/Faro" -format UDZO -ov "$image"
fi
if [[ $identity != - ]]; then
    codesign --force --sign "$identity" --timestamp "$image"
fi
echo "$PWD/$image"
