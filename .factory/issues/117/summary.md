# Issue #117 — summary

Section/screen titles now expose heading semantics. Semantics-only, no visual change.

## Result

- Fix commit: branch `factory/issue-117-semantics-headings` (hash in PR).
- Verify PASS: `flutter analyze` clean; full `flutter test` 660 passed, 1 failed =
  pre-existing #113-owned hero test (base predates PR #118/#120). 4 new semantics
  tests pass; tests were red before the fix (header inventory was only
  Episodes/Videos from the pre-existing `_Heading` widget).
- Push/PR: draft PR by orchestrator; merge stays human.

## What changed

- Wrapped with `Semantics(header: true)` (reusing the existing `_Heading` pattern):
  library Videos count line, folder section header (button+label retained),
  vocabulary screen title, review film-bar title.
- Already-correct `_Heading` titles (Videos/Episodes/trail) verified by tests, untouched.
- Review brand wordmark intentionally not flagged (it is the app name, not a heading).

## Residual risks (from verify, accepted LOWs)

- Unrelated `dart format` reflow in review_screen.dart (expression identical).
- `isSemanticsHeader` test helper duplicated in 3 test files (2 lines each,
  no pre-existing shared helper; test-only).
- Merge overlap with #116: LOW — hunks disjoint from #116's folder_card changes;
  re-run library semantics tests after whichever lands second. This base also
  predates #116 layout, so Movies/Shows-as-sections wording maps to folder
  headers here; re-map on rebase if needed.
