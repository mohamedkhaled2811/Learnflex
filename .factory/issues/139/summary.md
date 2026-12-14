# Issue #139 summary — Snippet switch frame bleed

## Root cause
Untagged global readiness: a card faded in on the engine's frames signal alone (video-params, true before first presented frame), seek switches inherited readiness instantly, concurrent openFor calls raced, and Player.open never cleared the previous file's texture frame. Hovering B briefly presented A's continuing frames.

## What shipped
- Ui: generation-tagged readiness — a card fades in only when frames landed for ITS switch generation AND a playback position presented after that switch's open/seek completed (position half is a presentation proxy; media_kit exposes no first-frame signal). Switches serialized through a queue; exited-while-queued hovers never open; stale completions can't claim the loaded path. Bounded retired-token lifecycle (pending-only) and params-false carry-over clearing added in correction round.
- Data: MediaKitHeroPreviewPlayback.open() now awaits Player.stop() (unload; zeroed params) before load — previous texture frame unloaded before new load starts. Seek path unchanged (same-file pre-seek frame behind the ui generation/opacity gate; documented residual).

## Commits
c1c7c5a ui generation gate · 856c470 ui hardening · a8b5e46 data stop-before-open (plan 96c0eb9, request 03a1776)

## Verification
Ui phase PASS (738), correction+data combined PASS (740, analyze clean). 7 regression tests red pre-fix at opacity seam, kept. Disclosure: pixel-level texture clearing after mpv stop is unprovable from Dart/native sources — **operator runtime sweep required before merge/close**: hover A→B (no A-frame bleed incl. first frames), rapid A→B→C, same-file re-hover, cold-start first hover, hero launch/featured-change.

## Residuals
- Seek-path pre-seek frame during seek latency (same file; gated by opacity until post-seek position).
- frames-false carry-clear corner unreachable via current emissions (verify-traced).
