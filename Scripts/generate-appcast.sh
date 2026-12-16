#!/bin/bash
# Writes the Sparkle appcast with one more entry: the disk image of a release, signed with the
# update key.
#   Scripts/generate-appcast.sh <disk image> <tag> <build number> [<output>]
#
#   SPARKLE_PRIVATE_KEY   the update key, as Scripts/generate-sparkle-key.swift prints it
#   CHANNEL               stable (default) or beta
#   EXISTING_APPCAST      the current appcast; the new entry goes in front of its entries
#
# sign_update comes with Sparkle: `swift package resolve` fetches it.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
(( $# >= 3 )) || { echo "Usage: Scripts/generate-appcast.sh <disk image> <tag> <build number> [<output>]" >&2; exit 1; }
image=$1 tag=$2 build=$3 output=${4:-appcast.xml}
channel=${CHANNEL:-stable}
repository=https://github.com/saeedvaziry/faro
version=${tag#v}

fail() { echo "$1" >&2; exit 1; }
[[ -f $image ]] || fail "$image isn't there."
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-beta\.[0-9]+)?$ ]] || fail "$tag isn't a release tag: v1.2.3 or v1.2.3-beta.45."
[[ -n ${SPARKLE_PRIVATE_KEY:-} ]] || fail "SPARKLE_PRIVATE_KEY isn't set. The app rejects unsigned updates."
sign_update=$root/.build/artifacts/sparkle/Sparkle/bin/sign_update
[[ -x $sign_update ]] || fail "$sign_update isn't there. Run swift package resolve first."

signature=$(printf '%s' "$SPARKLE_PRIVATE_KEY" | "$sign_update" --ed-key-file - -p "$image")
[[ -n $signature ]] || fail "$image couldn't be signed."
channel_element=""
[[ $channel == stable ]] || channel_element=$'\n'"      <sparkle:channel>$channel</sparkle:channel>"

item=$(mktemp)
trap 'rm -f "$item"' EXIT
cat > "$item" <<ITEM
    <item>
      <title>Version $version</title>
      <pubDate>$(LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S %z")</pubDate>$channel_element
      <sparkle:version>$build</sparkle:version>
      <sparkle:shortVersionString>$version</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>26.0</sparkle:minimumSystemVersion>
      <sparkle:fullReleaseNotesLink>$repository/releases/tag/$tag</sparkle:fullReleaseNotesLink>
      <enclosure url="$repository/releases/download/$tag/$(basename "$image")" sparkle:edSignature="$signature" length="$(stat -f%z "$image")" type="application/octet-stream" />
    </item>
ITEM

if [[ -n ${EXISTING_APPCAST:-} && -f $EXISTING_APPCAST ]]; then
    VERSION=$version python3 - "$EXISTING_APPCAST" "$output" "$item" <<'MERGE'
import os, sys
existing, output, item = sys.argv[1:4]
version = os.environ["VERSION"]
appcast = open(existing, encoding="utf-8").read()
entry = open(item, encoding="utf-8").read()
if f"<sparkle:shortVersionString>{version}</sparkle:shortVersionString>" in appcast:
    # Published before: keep the entry and the signature it was given then.
    sys.stderr.write(f"Version {version} is in the appcast already.\n")
else:
    first = appcast.find("<item>")
    if first == -1:
        end = appcast.find("</channel>")
        if end == -1:
            sys.exit(f"{existing} isn't an appcast.")
        start = appcast.rfind("\n", 0, end) + 1
        appcast = appcast[:start] + entry + appcast[start:]
    else:
        appcast = appcast[:first] + entry.lstrip() + "    " + appcast[first:]
open(output, "w", encoding="utf-8").write(appcast)
MERGE
else
    cat > "$output" <<APPCAST
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" xmlns:dc="http://purl.org/dc/elements/1.1/">
  <channel>
    <title>Faro Updates ($channel)</title>
    <link>$repository</link>
    <description>Updates for Faro ($channel channel)</description>
    <language>en</language>
$(cat "$item")
  </channel>
</rss>
APPCAST
fi

grep -q 'sparkle:edSignature' "$output" || fail "$output has no signed update in it."
echo "$output"
