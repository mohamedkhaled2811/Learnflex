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

---

# Correction round 2 (2026-12-15) — operator sweep FAIL → advance gate

## Operator evidence
Recording (62.2s, PR #141 comment) + 8 frames: library home, hero playing, sequential hovers across different files; bleed frames FROZEN (previous file's last frame held in native texture). Audio STT unavailable to builders (shell allowlist) — proceeded from frames + code trace.

## Root cause (round 2)
Round-1 gate counted any post-open/seek position. Real engine announces params/time-pos (load 0, start target) before first presented frame; `stop()` zeroes params but never clears texture; same-size switches never resize. B faded in while texture still held A's last frame.

## Fix shipped
- Ui `2b3d7e6`: readiness lands only when playback advances past an earlier position at/beyond switch target (anchor rule; backward-seek reseats; no-frames fallback same rule locally).
- Data: BLOCKED with evidence (request 005) — no Dart-reachable presented-frame signal or surface-clear in media_kit 1.2.6. Honest fix = vendored native signal (`app/third_party/media_kit_video/**`), assigned to ui in factory.yaml (orchestrator routing decision); UI native phase then BLOCKED-permission: enforcement is `.opencode/agents/factory-ui.md`, not regenerated, and orchestrator cannot edit it. **Operator action needed: re-run adapter regen, then re-dispatch 005 (trace-ready, ~6 files; presented-frame option; then data step 3 folds into framesReady).**

## Verification (round 2)
- Builder + independent verify PASS: 3 new tests red pre-fix → green; hover 30/30, hero+hover 36/36, full suite 743, analyze clean, architecture/l10n guards green.
- Verify findings: F1 minor fallback parity hole (unreachable shipped) + F3 stale comments → bundled into pending 005 UI phase. F2 PR-body disclosure updated at push.
- UX triage: 0 confirmed UX findings; 5 rejected, doc-debt confirmed (bundled 005), F2a/F5 deferred to 005. Scenario NOT RUN (no hover scenario exists; shell denied; benchmark exe points at main checkout). Report: `.factory/issues/139/ux-triage-round2.md`.

## Residuals (round 2)
- Pixel-level texture proof still requires operator runtime sweep on new head (A→B, rapid A→B→C, same-file re-hover, switch-while-loading, cold-start, paused hero) — sweep gate retained on PR.
- Native presented-frame guarantee pending 005 after operator agent-file regeneration; Linux/macOS vendored parity follow-up.
- Issue #139 stays OPEN/in-progress; PR #141 merge stays human + sweep-gated.
