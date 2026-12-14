# UI → orchestrator (route to factory-data): clear shared texture on media switch

Issue #139 root-cause second half. The UI phase fixed every
presentation-seam path by construction (generation-tagged readiness,
serialized switches, seek re-presentation) in
`hover_preview_frame.dart`. One real-engine window remains that only
the engine impl in `data/` can close airtight:

- `app/lib/features/library/data/media_kit_hero_preview.dart:38-40` —
  `framesReady` maps `videoParams` `(dw ?? 0) > 0 && (dh ?? 0) > 0`:
  true at track load, before the new file's first frame is presented.
- `:51-62` — `open()` loads new media without clearing the previous
  media's last frame from the shared texture, so between params-true
  and B's first presented frame the texture still holds A's frame.
  The UI gate now also requires a presented position, which in
  practice closes the visible window, but media_kit exposes no
  first-frame-presented signal (`PlayerStream` checked: no such
  stream), so the position half is a strong proxy, not a proof.

## Requested change (data layer, `MediaKitHeroPreviewPlayback.open`)

Before loading new media, clear the texture of the previous media —
e.g. `await _player.stop()` (unload; texture falls back to the `fill`
colour) ahead of the existing `setVolume(0)` + `Player.open(...)`.
Side benefits to verify: `stop()` emits zeroed video-params, which
resets the `distinct()` in `framesReady` so the new file's
params-true always emits fresh.

## Acceptance

- After any `open()` switch on the shared hover engine, the texture
  can never present the previous file's frame (cleared before load).
- Cold-start ordering preserved: `prepare()` still precedes the first
  `open()` (`hover_preview_frame.dart` awaits it); hero engine (same
  class, one open per instance) still plays from launch.
- Hover regression suite stays green:
  `flutter test test/features/library/presentation/hover_preview_frame_test.dart test/features/library/hero_video_preview_test.dart`
  in `app/`, plus a data-level test or recorded manual check that a
  switch shows no previous frame.

## Why not UI

Presentation cannot clear a native texture it does not own, and no
media_kit stream distinguishes "params known" from "first frame
presented". Clear-on-open is the by-construction fix at the owner of
the texture.
