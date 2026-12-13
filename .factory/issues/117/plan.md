# Issue #117 — plan (semantics headings)

Blocked by #116 — claimed only after #116 `factory:done`. Worktree:
`Learnflex-wt-117`, branch `factory/issue-117-semantics-headings`.

## Problem (from issue)

Library section structure (Videos count, Movies/Shows folder sections,
Episodes heading) is visual only: automation inventory shows no headings,
one flat button list. Same likely applies to vocabulary/review titles.

## Frozen contract

- Section titles expose `Semantics(header: true)` (or the repo's established
  heading pattern if one exists — search first, reuse it).
- No visual change whatsoever (semantics only → no evidence screenshots;
  state that in report).
- Scope: library section titles first; vocabulary + review screen titles
  checked and flagged the same way where they are section/screen headings.

## Phases

1. **ui**: find section-title widgets (library sections/folder headers/
   Episodes heading, vocabulary screen title, review screen title), wrap or
   annotate with header semantics using existing widgets/patterns; add
   semantics tests asserting header flags (`tester.ensureSemantics()` +
   node inspection following existing test patterns).
   Owned: `app/lib/features/*/presentation/**`, test mirrors.
   Baseline: this base predates PRs #118/#120 — library_screen_test hero
   failure (1) is pre-existing here; do not touch that test's hero assertion.
   Library layout tests from #116 are also absent in this base — if your
   heading changes overlap library screen test expectations, keep changes
   minimal and report; do not port #116/#118 fixes.
2. **verify**: analyze + full flutter test (baseline = the 1 hero failure).
3. **commit** (fix + artifacts, named paths).
