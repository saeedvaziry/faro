# Bar · See it coming.

A 24-second launch film with a 120 BPM original score. Run commands from the repository root on macOS. The generated media lives in `dist/film`, which Git ignores.

## Watch and share

Run `node Film/review.mjs` to open a local review server at [127.0.0.1:4724](http://127.0.0.1:4724/). It serves only the review files and checks for new cuts between playbacks. Stop the server with Control-C.

| File in `dist/film` | Use |
| --- | --- |
| `Bar-4K.mp4` | 3840 × 2160 master, 30 fps |
| `Bar-1080p.mp4` | 1920 × 1080 copy, 30 fps |
| `Preview.mp4` | 960 × 540 preview, 15 fps |
| `Bar.wav` | Original music and sound effects, 48 kHz stereo |
| `Bar-poster.jpg` | 4K cover image |
| `Storyboard.jpg` and `stills/` | Six key frames |
| `Bar.blend` | Editable 3D coast, two camera moves and animated water |

## Rebuild

The production used Baku CLI 0.6.1 with Metal, the macOS Swift toolchain, Node 24, FFmpeg and ffprobe. The film uses the app icon, provider marks and nighttime artwork from this checkout. See the repository’s Licenses directory for the provider artwork notices.

```sh
bash Film/coast.sh
bash Film/finish.sh all
node Film/verify.mjs
```

The first command renders 122 transparent frames. It reuses `dist/film/Bar.blend` if present, so edits made in Blender survive. To rebuild the geometry from source, move that scene to a backup name first. The scripts replace generated frames and exports under `dist/film`. The app and its settings are independent of this workflow.

The second command compiles the compositor and makes the mix, stills, preview and final cuts. Run only the stages needed for a change. For example, after a title edit, run `bash Film/finish.sh compile`, then `bash Film/finish.sh preview`. The other available stages are `sound`, `board`, `web` and `master`. A changed soundtrack requires a new video export.

## Scene notes

- `beacon.js`, `swell.js` and `track.js` run as Psychoscript through Baku. The camera approaches the lantern in frames 1–90, then pulls back for the app icon in frames 91–122. The water mesh uses paired sine and cosine shape keys for eight wavelengths. The camera projection in `work/track.json` keeps the animated light centered on the lens.
- `Coast.swift` adds the sky, haze, rotating beam, flare and transition to the original SVG icon. `Canvas.swift` draws type, icons and lighting. `Cut.swift` draws the interface and titles. `main.swift` maps each shot to the 30 fps timeline.
- The interface is a recreation with sample data. Both tools have half of a five-hour allowance left. Claude Code has three hours elapsed and two until refill. Codex has two hours elapsed and three until refill. At its current pace, Codex runs out an hour early. The notification assumes alerts are on. A cursor shows the developer switching tools manually.
- `score.mjs` synthesizes the instruments, key presses, surf, sweeps and alert. The music stops from 13 to 15 seconds. The returning two-note cue matches the app reveal.
- `verify.mjs` checks the encoded frame count, duration, audio, two-second break, extended dark sections and supporting files. It also accepts individual export filenames.
