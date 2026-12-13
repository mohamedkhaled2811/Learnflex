# Issue #113 — plan (test-only fix)

Full `flutter test` today: 657 passed, 1 failed =
`library_screen_test.dart` "the library opens with every video and the one to resume",
first failure `find.text('Show')` finds 0 (hero breadcrumb).

## Frozen contract

- Production behavior unchanged. The hero breadcrumb was removed intentionally
  (commit `9327a6b`); hero titles are file names since `5043f0c`.
- Only `app/test/features/library/library_screen_test.dart` changes, unless
  investigation proves a production regression outside that intentional
  cleanup — then STOP and report BLOCKED with evidence instead of editing prod.

## Phase

1. **ui** (`factory-ui`): run the single test file; diagnose every assertion
   (breadcrumb, title text, progress readout, coming-up, Episodes, counts)
   against current hero/library rendering; update stale expectations to the
   current intended UI; keep assertions meaningful (hero title = file name,
   resume progress text = current l10n format).
   Owned: `app/test/features/library/library_screen_test.dart` only.
   Verify: `flutter test test/features/library/library_screen_test.dart`, then `flutter analyze` (in `app/`).
2. **verify** (`factory-verify`): full `flutter test` — expect 0 failures
   (previous baseline failure is this issue's to remove).
3. **commit** (`factory-committer`): one commit, named paths only.
