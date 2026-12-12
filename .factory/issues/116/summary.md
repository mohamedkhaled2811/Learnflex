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
