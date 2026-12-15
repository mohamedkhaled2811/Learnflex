Refs #139 (issue closes after merge — do not merge on automated checks alone; a quick operator re-sweep on the current head is advised, see below)

## Problem

Hovering video A plays its snippet fine; moving to video B briefly showed a bit of A's snippet continuing from where it stopped before B's snippet started. The previous card's frames bled into the next card during the switch.

## Root cause

The engine announces video params and playback positions (load zero, start target) before the new file's first frame is presented into the shared native texture, which still holds the previous file's last frame (`stop()` never clears the texture). Any gate counting those announcements as "presented" fades the new card in over the old file's frozen frame.

## Fix

- **Ui (`c1c7c5a`, `856c470`, `2b3d7e6`)**: generation-tagged readiness with serialized switches; readiness lands only when playback **advances past an earlier position at/beyond the switch target** (anchor rule; backward-seek reseats the anchor; the no-frames fallback applies the same rule). Announcement-only positions (frames signal, load zero, start target, stale pre-seek) can no longer fade a snippet in. Retired hover tokens are bounded (pending-only).
- **Cleanup round 3 (`f0c28c6`, `c426ec8`)** — operator-confirmed fix, then a read-only audit found two redundant mechanisms, removed with operator approval (62 deletions, 0 additions):
  - data: dropped the explicit pre-open `Player.stop()` — media_kit 1.2.6 `Player.open()` already awaits `stop(open: true)` internally before loading (params zeroed there, so `framesReady` still falls inside `open()`).
  - ui: dropped the unreachable frames-false carry-clear branch (post-reset emissions can never satisfy its guard) and its synthetic-fake-only test.

## Known limitation — request 005 (not a merge blocker unless you want it)

There is no Dart-reachable presented-frame signal or surface-clear in media_kit 1.2.6, so the advance gate is a strong proxy, not a by-construction guarantee. The airtight fix (presented-frame signal in the vendored `media_kit_video` native output, assigned to the ui layer in `factory.yaml`) is tracked in `.factory/requests/005-data-to-ui-presented-frame-signal-139.md` and remains blocked on regenerating `.opencode/agents/factory-ui.md` permissions. Disclosed, not oversold.

## Verification

- Operator runtime sweep on pre-cleanup head `edc2e9b`: **bug confirmed fixed**.
- Cleanup round: `flutter analyze` clean; full `flutter test` **742 passed** (743 baseline − 1 removed synthetic-only test). Independent read-only verify: **PASS** — diff scope exactly the two removals, required mechanisms (generation gate, queue, bounded retired tokens, advance gate) intact, both removal claims re-traced from media_kit source. Sidecar untouched.
- UX triage round 3: scenario not run (no hover-preview scenario exists in the ux-analyzer project); 0 confirmed / 3 rejected new findings, no user-visible change. Report in `.factory/issues/139/ux-triage-round3.md`.

## ⚠ Advised quick operator re-sweep on current head before merge

The bug was confirmed fixed on `edc2e9b`; the cleanup only removes a redundant stop whose work `open()` already does internally, plus a dead branch — but the open path changed, so a short sanity pass is prudent:

1. Hover A → B: no A-frame bleed on B, including B's very first frames
2. Rapid sweep A → B → C: no cross-card frames, snippets still play
3. Same-file re-hover (seek path): no stuck still, snippet fades in
4. Cold-start: first hover after launch plays (existing regression check)
5. Hero: launches/plays normally, unaffected during hovers
6. No black-box flash or hang during switches

Produced via the repo's AI factory (issue #139). Merge stays human.
