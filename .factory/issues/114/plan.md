# Issue #114 — plan (accessible names for icon-only buttons)

Audit found actionable buttons with no rendered text and no accessible name
(role fallback "button") on player-family and library screens.

## Frozen contract

- No visual change: controls stay icon-only where they are today; they gain
  accessible names only.
- Names reuse existing localized strings for the same action where one exists
  (check `app_en.arb`/`app_ar.arb` first); new keys only when no string exists,
  added to both languages.

## Phases

0. **ui audit** (same ui phase, first step): enumerate every icon-only
   actionable element lacking an accessible name on library, player,
   pre-watch, review, vocabulary screens. Method: inspect widgets for
   IconButton/GestureDetector/InkWell icon buttons without tooltip/Semantics,
   cross-checked with semantics in existing widget tests
   (`tester.ensureSemantics()` dumps). Known candidate areas from the audit:
   player chrome icon buttons, feed panel toggles, word-card icon actions,
   library header icon buttons. Buttons whose tooltip already becomes the
   UIA name (e.g. "Back to library" CtlButton) are NOT defects — verify via
   semantics dump before touching.
1. **ui fix** (same phase): add Semantics labels (or tooltip where the widget
   pattern uses it, e.g. `CtlButton.label`, `ActionPill.tooltip`→semantics)
   for each confirmed unnamed control + semantics assertions in widget tests.
   Owned: `app/lib/features/*/presentation/**`, `app/lib/*.dart`,
   `app/lib/core/widgets/**`, `app/lib/l10n/**`, test mirrors.
2. **verify**: analyze + full flutter test (baseline: the #113 library test
   failure may still exist in this worktree — report it as baseline if so,
   do not fix it here).
3. **commit**.
