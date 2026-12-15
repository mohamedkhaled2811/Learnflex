# UI → data: presented-frame signal for the shared hover texture

Issue #139 correction round 2. The operator runtime sweep on PR #141
head still reproduced the bleed, and the UI phase fixed its half by
construction at the presentation seam (generation-tagged readiness
now lands only when playback advances past an earlier position at or
beyond the switch target — see `hover_preview_frame.dart`). One
engine-side guarantee gap remains that only the data/engine layer can
close airtight:

- `Player.open()` (media_kit native) completes after issuing
  `loadlist`/`playlist-pos`, not after the new file's first frame is
  presented; `video-params` and `time-pos` announcements (load zero,
  start target) all fire before presentation.
- `Player.stop()` (shipped under request 003) does not clear the
  texture: the vendored Windows `VideoOutput` only redraws the ANGLE
  surface on mpv's render-update callback, so the previous file's
  last frame stays in the surface until the new file's first frame
  renders. Same-size switches never resize, so no new surface either.
- `PlayerStream` exposes no first-frame-presented signal (checked
  media_kit 1.2.6 `player_stream.dart` end to end).

## Requested change (data layer, owner of `MediaKitHeroPreviewPlayback`)

Either, in order of preference:

1. Expose a presented-frame signal from the real engine (e.g. wrap
   the render-update/`MPV_EVENT_VIDEO_RECONFIG`-adjacent presented
   frame edge the vendored output already sees) through
   `FramesReadyPlayback`, so presentation can gate on an actual
   presented frame instead of the advance proxy; or
2. Clear the previous frame from the texture surface on stop/open
   (render a blank/fill frame before loading new media), so no
   stale frame can ever be the surface content between switches.

## Acceptance

- After any open/seek switch on the shared hover engine, the texture
  surface can never present the previous file's frame — including
  the window between the new file's params/target announcements and
  its first presented frame.
- Real-engine check (not a fake): hover A→B, rapid A→B→C, same-file
  re-hover, switch while loading — no previous-frame presentation;
  cold-start `prepare()` ordering and hero playback unchanged.
- Hover regression suite stays green:
  `flutter test test/features/library/presentation/hover_preview_frame_test.dart test/features/library/hero_video_preview_test.dart`
  in `app/`.

## Why not UI (already done there)

Presentation cannot render into or clear a native texture it does
not own, and no dart-side stream distinguishes "params/target known"
from "frame presented into the surface". The UI advance gate closes
the visible window in practice; this request is the by-construction
engine guarantee behind it.
