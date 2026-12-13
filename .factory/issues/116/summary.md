# Issue #116 — summary

Library cards: two-tier titles below thumbnails on wider cards.

## Result

- Fix commit: branch `factory/issue-116-library-titles` (hash in PR), on top of
  cherry-picked template sync `9e0cef0`.
- Verify PASS: `flutter analyze` clean; full `flutter test` 670 passed, 1 failed =
  pre-existing #113-owned hero test (this base predates PR #118; rebase after
  #118 merges). Splitter tests 13/13, adjacent-episode grid test green.
- Evidence: `.factory/evidence/116/before.png` / `after.png` committed on the
  branch — same fixtures/harness both sides (6 narrow chips + 1-line overlay
  titles → 4 wider chips + More, two-tier titles below thumbnails). Renders use
  the flutter-test Ahem font (glyph boxes); layout/geometry is the comparable
  signal, exact strings are covered by widget tests.

## What changed

- `splitVideoTitle` in `library_labels.dart`: confident-only trailing
  technical-token split (≥2 tokens or 1 strong token), whole string stays
  primary otherwise; 13 unit tests.
- `VideoCard.titleMaxLines` 1 → 2 (single shared constant); shared `CardTitle`
  widget renders primary (clamp 2) + optional muted secondary below thumbnail
  on grid cards and folder chips; full title in semantics + tooltip.
- Folder rows: ~4 wider chips (new `LibrarySize.folderChip/folderChipMax/folderChipGap`
  tokens, `AppScale.s220` step) + More tile.
- Tests: splitter unit tests; adjacent-episode distinguishability test;
  More-count updates. Hero assertions untouched (#113 scope).

## Post-verification corrections (v3 splitter, duration, hover)

Operator-requested rounds after the first verify PASS, each re-verified:

1. **Splitter v3** — corpus-validated on the operator's 29-file library
   (27/29 clean primaries; current splitter had scored 10/29): token-classify
   trailing run + bracket pre-strip + spaced-codec joins + expanded vocabulary.
2. **Duration relocation** — badges off thumbnails; duration now small muted
   text at bottom-right of the below-title block (grid + folder chips).
3. **Hover snippet playback** — shared `HoverPreviewFrame`: 350ms debounce,
   per-hover engine via the existing `HeroPreviewPlayback` factory, muted,
   seek = saved pos −10s, 30s loop window, generation-guarded lifecycle with
   exactly-once disposal (pending-open deferral + identity-threaded callbacks;
   strict fake throws on double-dispose). No play disc, no dimming, pointer
   cursor; identical behavior for grid videos and folder chips.
4. Dead `FrameBadge`/`FrameHover` widgets and orphaned thumb tokens removed.

Final verify PASS: 689 tests, 0 failures. Runtime spot-checks (orchestrator):
layout/splitter/duration confirmed in the built app; hover snippet not
observed within ~8s on a 4K HEVC title (slow first-frame decode suspected;
state machine covered by fake-engine tests — operator to confirm in-session).

Evidence after.png recaptured same-fixture after these changes (local only,
published to the orphan evidence branch for the PR; never committed here).

5. **Black-frame gate** (operator-reported: some titles showed black instead
   of a snippet) — visibility now gates on actual frames (`videoParams`
   dw/dh > 0 via the new `FramesReadyPlayback` subtype; hero preview gated
   identically), position-only fade kept for non-capable engines, and a 2.5s
   stall timeout falls back to the still. Worst case is now the thumbnail,
   never a black box. Cross-layer touch (flagged): the sole engine impl in
   `data/media_kit_hero_preview.dart` gained the `framesReady` stream.
   Verified PASS (690 tests). Residual minors: hero capable-path and
   stale-stall-after-successor paths are trace-verified without dedicated
   tests; a DV profile that reports params but presents black would still
   slip the gate (runtime check by operator on affected titles).
6. **Exactly-once hardening** — pending-open deferral (release during open
   defers disposal to the completion branch), per-engine identity-threaded
   callbacks (late errors from superseded engines ignored), strict fake
   (throws on double-dispose), dead FrameBadge/FrameHover + orphan thumb
   tokens removed. Verified PASS (690 tests, incl. stream-error-during-
   pending-open test).

7. **Single shared preview engine** (operator runtime reports: black
   snippets on some titles; first hover worked, later hovers silently
   still; resume-card snippet never appeared). Root causes found and fixed:
   per-hover engine churn racing dispose (successive hovers dead),
   hero+hover concurrent decoders (some titles never present frames), and
   a deterministic hit-test block — the resume card's `ContinueMark`
   full-frame border box swallowed pointer-enter events so its snippet
   never started. Now ONE `HoverPreviewController` engine serves hero +
   all hovers (seek-not-reopen for the loaded path, switch-back on leave,
   hero paused-headless via token ownership — actually hero shares the
   engine and hides while a snippet owns it), `IgnorePointer` on the mark,
   frames-readiness carried as controller state so seek switchbacks are
   visible immediately, exactly-once disposal at owner unmount with
   identity-threaded callbacks. Verified PASS (694 tests). Accepted
   residuals: params-loss (`dw/dh→0`) does not hide an already-ready hover
   snippet (hero does; no realistic trigger found); stale open completion
   can redundantly clear loaded-path state (self-heals by re-open);
   real-device sequential-hover behavior on DV/HDR titles remains the
   operator's runtime confirmation.

8. **Dual playback restoration** (operator: hero must keep playing during
   hover; frozen hero not acceptable). Final architecture: hero owns its
   engine uninterrupted (legacy lifecycle restored, frames gate kept);
   ONE shared hover engine reused across all cards (seek-if-loaded,
   pause-on-leave, dispose once at screen unmount); hero never paused or
   switched by hover. Two concurrent decoders is the accepted design —
   per-title contention failure degrades that snippet to its still while
   the hero keeps playing (never black, hero unaffected). Verified PASS
   (694 tests). Accepted minors: no hero-capable-path dedicated test
   (trace-verified), stale-stall-after-successor untested (trace-verified),
   no same-method evidence pair for hover state (golden harness cannot
   show playback; integration-test opacity assertions carry the proof).

9. **Folder-video pointer cursor** (operator: cursor over videos inside a
   folder didn't match regular videos). Root cause: folder-path cards are
   `InkWell`-based; `InkWell`'s adaptive cursor resolves to `basic` and, as
   innermost non-defer region, shadowed the explicit click regions grid
   cards relied on. Fix: `HoverPreviewFrame` MouseRegion sets `click`
   explicitly (shared frame, both paths); chip/folder InkWells pass
   `mouseCursor: click`. Effective-cursor test (tracker-level) covers chip
   frame/title + grid frame/title; reproduced pre-fix (basic) then green.
   Verified PASS (695 tests).

10. **Cold-start first hover dead** (operator: fresh launch, first hover
    plays nothing; second video works; back to first works). Root cause:
    `VideoController` creation is async (post-frame → handle → decoder
    query → subscribe → texture) and only began at first `video()` build,
    after `_start` had already issued `open()`; mpv `video-params` is
    broadcast/no-replay, so the first open's params event was lost forever
    for that open (texture never sized). Fix: creation forced at engine
    construction; subtype-only `FramesReadyPlayback.prepare()` awaits the
    controller platform future (subscribed + texture) before any first
    open — hover and hero callers. 3 cold-start regression tests red
    pre-fix by construction in fake model. Scope exception accepted by
    orchestrator: single impl file in `data/` touched by ui phase (race
    lives there; interface addition pure-Dart in presentation). Record
    corrections from verify: no open-paused sequencing exists (prod opens
    `playing: true`; stale safety rests on pre-existing rechecks); fake
    fidelity is a proxy model, prod correctness rests on source trace.
    Accepted residual: `prepare()` has no timeout (pathological texture
    creation would wedge later hovers; timeout risks reintroducing the
    race). Verified PASS (698 tests).

## Residual risks (from verify)

- No recorded base-red run; discrimination rests on new-API/new-layout
  finders failing on base by construction (noted, minor).
- Media-extension strip applies even when split is unconfident (a title
  literally ending `.ts` would lose that token from primary display; full
  title still in tooltip/semantics). Accepted, negligible.
- Variable title-block height (no reserved height): mixed rows may have
  ragged bottoms; accepted over fixed-height overflow risk.
- Merge order: rebase onto main after PR #118 merges (both touch
  `library_screen_test.dart`, different hunks; template-sync cherry-pick
  duplicates main `2214b6e` content).
