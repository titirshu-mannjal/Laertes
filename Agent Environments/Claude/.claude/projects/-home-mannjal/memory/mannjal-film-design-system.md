---
name: mannjal-film-design-system
description: "Type, palette and motion grammar of the Mannjal product film, plus the fact that no source project exists locally"
metadata: 
  node_type: memory
  type: project
  originSessionId: f13acfd4-19b3-4bea-95d2-5afb5b60b8ef
  modified: 2026-09-21T07:52:20.210Z
---

The Mannjal product film (delivered as `~/Downloads/VIDEO-2026-09-20-20-01-07.MP4`, 72s, 1280x720, 30fps, no audio) has **no source project on this machine** — the container is tagged `Core Media Video` / `mp42`, i.e. a WhatsApp/iOS transcode of a delivery copy. Any edit must be done by compositing onto the rendered frames.

Design system, derived by measurement on 2026-09-21:

- **Typeface: Poppins.** Diagnostic: single-storey geometric `a`, flat stroke terminals, angled `t` apex, circular `G` with no spur. SemiBold (600) for headings/captions, Regular (400) for the `sarvam` wordmark. Display tracking is tight — roughly −0.05em.
- **Palette:** amber accent `#FFBA00`, text white `#FFFFFF`, muted footnote grey ~`#B0A392`. Card underlines run amber→mint.
- **Motion grammar:** no hard cuts anywhere (one continuous piece with cross-dissolves); headings enter and exit with a ~4-frame blur+fade; body lines reveal with a left-to-right soft-edged wipe; scene changes bloom to white.
- **UI panels in the light scenes use a different humanist sans** (double-storey `a`) — that split is deliberate (product UI vs. caption), so don't "fix" it.

**Why:** re-deriving this takes a long font-matching and pixel-measurement pass.

**How to apply:** for future edits, erase old text with a genuine clean plate taken from a text-free frame (feathered alpha) wherever the background has grid lines — `delogo` smears them; `delogo` is only safe on featureless gradients. See [[ffmpeg-overlay-pitfalls]].
