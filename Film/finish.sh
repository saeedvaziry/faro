#!/bin/bash
# Run from anywhere inside this checkout. Assumes the Baku frames are complete.
set -euo pipefail
cd "$(dirname "$0")/.."
dest=dist/film
scratch=$dest/work
mkdir -p "$scratch" "$dest/stills"
compile_cut() {
    swiftc -module-cache-path "$scratch/modules" -O -whole-module-optimization Film/*.swift -o "$scratch/film"
}
score() {
    node Film/score.mjs
    ffmpeg -y -loglevel error -f s16le -ar 48000 -ac 2 -i "$scratch/mix.pcm" -af 'volume=-1dB' -metadata 'title=See it coming.' -c:a pcm_s16le "$scratch/Bar.wav"
    mv "$scratch/Bar.wav" "$dest/Bar.wav"
}
storyboard() {
    local frames=(67 135 232 337 523 680)
    "$scratch/film" poster 3840
    "$scratch/film" stills 1920 "${frames[@]}"
    for i in "${!frames[@]}"; do
        cp "$scratch/shot-${frames[i]}.jpg" "$scratch/still.jpg"
        mv "$scratch/still.jpg" "$dest/stills/$((i+1)).jpg"
    done
    ffmpeg -y -loglevel error -framerate 1 -start_number 1 -i "$dest/stills/%d.jpg" -vf 'scale=960:540,tile=2x3:padding=8:margin=8:color=0x060b12' -frames:v 1 -q:v 2 -update 1 "$scratch/Storyboard.jpg"
    mv "$scratch/Storyboard.jpg" "$dest/Storyboard.jpg"
}
render_cut() {
    local label=$1 width=$2 fps=$3 preset=$4 crf=$5
    "$scratch/film" render "$width" 0 720 "$((30/fps))" |
      ffmpeg -y -loglevel error -stats -f rawvideo -pixel_format bgra -video_size "${width}x$((width*9/16))" -framerate "$fps" -i - -i "$dest/Bar.wav" \
      -vf 'scale=in_range=full:out_range=tv:out_color_matrix=bt709,format=yuv420p' \
      -metadata 'title=Bar — See it coming.' -colorspace bt709 -color_trc bt709 -color_primaries bt709 \
      -c:v libx264 -preset "$preset" -crf "$crf" -g "$((2*fps))" -c:a aac -b:a 256k -movflags +faststart "$scratch/$label.mp4"
    mv "$scratch/$label.mp4" "$dest/$label.mp4"
}
case "${1:-all}" in
  compile) compile_cut ;;
  sound) score ;;
  board) storyboard ;;
  preview) render_cut Preview 960 15 fast 19 ;;
  master) render_cut Bar-4K 3840 30 fast 15 ;;
  web) render_cut Bar-1080p 1920 30 medium 17 ;;
  all) compile_cut; score; storyboard; render_cut Preview 960 15 fast 19; render_cut Bar-4K 3840 30 fast 15; render_cut Bar-1080p 1920 30 medium 17 ;;
  *) exit 2 ;;
esac
