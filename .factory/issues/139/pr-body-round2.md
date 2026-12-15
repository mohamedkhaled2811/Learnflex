Refs #139 (issue closes after the operator runtime sweep below — do not merge on automated checks alone)

## Problem

Hovering video A plays its snippet fine; moving to video B briefly showed a bit of A's snippet continuing from where it stopped before B's snippet started. The previous card's frames bled into the next card during the switch.

## Round 1 fix (superseded in part — see round 2)

- **Ui**: generation-tagged readiness; switches serialized.
- **Data**: `MediaKitHeroPreviewPlayback.open()` awaits `Player.stop()` before loading.

Round-1 verification: 740 tests green, verify PASS — **but the operator runtime sweep on that head FAILED**: the bleed still reproduced (recording on this PR, 62.2s). Round 1's gate counted *any* post-open/seek position; the real engine announces params/time-pos before the first presented frame and `stop()` never clears the texture, so the previous file's frozen last frame still showed.

## Correction round 2

Operator recording findings: sequential hovers across different files (open-switch path); bleed frames are **frozen** (previous file's last frame held in the shared native texture surface), matching "from where it stopped". Mic-audio STT was unavailable to the builders (shell allowlist); findings rest on the provided frames + code trace.

- **Ui (`2b3d7e6`)**: readiness now lands only when playback **advances past an earlier position at/beyond the switch target** (anchor rule; backward-seek reseats the anchor; the no-frames fallback applies the same rule). Announcement-only positions (frames signal, load zero, start target, stale pre-seek) can no longer fade a snippet in.
- **Data**: BLOCKED with evidence (`.factory/requests/005-...md`) — no Dart-reachable presented-frame signal or surface-clear exists in media_kit 1.2.6. The by-construction engine guarantee needs a presented-frame channel signal in the vendored `media_kit_video` native output. That tree is now assigned to the ui layer in `factory.yaml`, but the native phase is **blocked on operator action**: `.opencode/agents/factory-ui.md` permissions were not regenerated after the glob amendment, so UI edits there are permission-denied. Re-running factory adapter regeneration unblocks it; the phase packet is trace-ready (~6 files), then a data step folds the signal into `framesReady`. Until then the UI advance gate is the sole protection — disclosed, not oversold.
- Minor verify findings F1 (fallback parity hole, unreachable with shipped wiring) and F3 (stale comments) are bundled into that pending UI phase.

## Verification (round 2)

- 3 new regression tests red pre-fix → green. `flutter analyze` clean; full `flutter test` **743 passed**; hover+hero suites 36/36; architecture/l10n guards green. Independent read-only verify: **PASS (code)**.
- UX triage: 0 confirmed UX findings (5 rejected, 1 doc-debt confirmed → bundled into 005 phase, 2 deferred to 005). Scenario not run: no hover-preview scenario exists in the ux-analyzer project. Report in `.factory/issues/139/ux-triage-round2.md`.
- No visual/layout change; timing logic only.

## ⚠ Required operator runtime sweep before merge

Pixel-level texture behavior cannot be proven from Dart/native sources (no first-frame-presented signal exposed). Before merging, please confirm on a Windows build of current head:

1. Hover A → B: no A-frame bleed on B, including B's very first frames
2. Rapid sweep A → B → C: no cross-card frames, snippets still play
3. Same-file re-hover (seek path): no stuck still, snippet fades in
4. Switch while previous snippet still loading: no previous-frame flash
5. Cold-start: first hover after launch plays (existing regression check)
6. Hero: launches/plays normally (incl. paused open), unaffected during hovers
7. No black-box flash or hang during switches

Produced via the repo's AI factory (issue #139; ui round 2 committed, data/native guarantee pending request 005 after agent-file regeneration). Merge stays human — and gated on the sweep above.
