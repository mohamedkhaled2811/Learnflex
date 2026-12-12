# Issue #113 — summary

Stale library hero test updated to the current intended hero. Test-only change.

## Result

- Fix commit: `1716511` on `factory/issue-113-library-hero-test`
  (`app/test/features/library/library_screen_test.dart` only, +16/−1).
- Verify PASS: `flutter analyze` clean; full `flutter test` **657 passed,
  0 failed** — the suite's single pre-existing failure is gone.
- Push/PR: draft PR opened by orchestrator (consent: factory PR policy +
  operator approval of batch flow). Merge stays human.

## What changed

- Removed `find.text('Show')` breadcrumb expectation (breadcrumb removed
  intentionally in `9327a6b` design cleanup; test not updated then).
- Added hero-scoped assertions: file-name title (`S01E02`) present inside
  `LibraryHero`, and `Show` absent inside the hero subtree.
- All other assertions verified already-correct against current rendering
  (progress readout, coming-up words, Episodes heading, counts) — unchanged.

## Lessons

- Fresh worktree needs `flutter gen-l10n` once (generated files gitignored);
  `flutter test` fails compilation without it. Now in builder/verify shell
  allowlists.
- Edit permissions anchored at the main checkout denied worktree paths; the
  phase agent recovered by moving its session into the worktree. Watcher
  dispatch in a worktree must run the session with the worktree as cwd from
  the start (watcher `--repo` per worktree does this).
- Dependency unblocked: #116 (library card titles) is now claimable.
