#!/bin/bash
# Render the transparent lighthouse sequence with Baku. Keep manual .blend edits if present.
set -euo pipefail
cd "$(dirname "$0")/.."
dest="$PWD/dist/film"
mkdir -p "$dest/work" "$dest/frames"
session="bar-coast-$$"
runtime="${BAKU_RUNTIME_DIR:-/private/tmp/barfilm-ba}"
run_baku() {
    ba --runtime-dir "$runtime" --session "$session" "$@"
}
trap 'run_baku --no-start session.shutdown >/dev/null 2>&1 || true' EXIT
if [[ -s "$dest/Bar.blend" ]]; then
    run_baku session.open --path "$dest/Bar.blend"
else
    run_baku session.reset --width 3840 --height 2160 --fps 30
    run_baku script "$PWD/Film/beacon.js" --root "$PWD"
    run_baku script "$PWD/Film/swell.js" --root "$PWD" --max_heap_mb 1536
fi
run_baku script "$PWD/Film/track.js" --root "$PWD"
run_baku scene.validate
if [[ ! -s "$dest/Bar.blend" ]]; then
    run_baku session.save --path "$dest/Bar.blend" --compress
fi
run_baku render.sequence --out_dir "$dest/frames" --frame_start 1 --frame_end 122 \
    --samples 24 --encode_mp4 "$dest/work/coast-$$.mp4"
