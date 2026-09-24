---
name: ffmpeg-overlay-pitfalls
description: Three ffmpeg/ImageMagick traps that silently corrupted a video composite on this machine
metadata: 
  node_type: memory
  type: reference
  originSessionId: f13acfd4-19b3-4bea-95d2-5afb5b60b8ef
  modified: 2026-09-21T07:52:35.359Z
---

Three traps hit while compositing PNG overlay sequences onto video here (ffmpeg 8.x, ImageMagick 7):

1. **`magick -size WxH xc:none` writes a 1-bit `graya` PNG, not RGBA.** Mixed with real RGBA frames in an image sequence, ffmpeg's image2 demuxer takes the pixel format from the *first* file and decodes the rest as garbage — the result was a fully black segment with no error. Normalise every frame: `mogrify -depth 8 -define png:color-type=6 -alpha on seq/*.png`.
2. **Timebase mismatch makes `overlay` emit the union of both inputs' timestamps** (1008 + 910 frames became 1909). Put `fps=30,settb=1/30` on *both* branches before `overlay`, and pin the output with `-frames:v N` plus `-fps_mode cfr -r 30`.
3. **`concat` *filter* fed from one decoded source buffers every later segment while the first is consumed** — RSS hit 3 GB and the encode stalled with no error. Render segments to separate files and join with the concat *demuxer* instead.

Also: `-vsync` is removed in ffmpeg 8 — use `-fps_mode`. And `magick montage` needs `-geometry WxH+x+y` with explicit size, or it lays everything out in one row.

**Why:** all three fail silently or with a misleading symptom, so they cost a lot of time to isolate.

**How to apply:** when compositing overlays onto video, normalise frame pixel formats first, force timebases on every overlay branch, and never use the concat filter across long segments of one input. Context: [[mannjal-film-design-system]].
