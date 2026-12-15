# Issue #140 — Library scrolling performance

## Symptom (operator words)
Scrolling performance in the library is bad (stuttery grid scrolling, worse at larger library sizes).

## Acceptance (measure-first)
1. Baseline quantified before changes (same harness before/after; report numbers).
2. Hot spots indicted by measurement or code trace, named individually.
3. Structural fixes at the right level; no visual change; semantics/headings/names intact; hover snippets intact.
4. Cross-layer causes → request file with measurements, no silent cross-layer edits.
5. Responsive duty: no new overflow at small sizes in touched surfaces (check 800×600 pump if layout touched).

## Phases
1. ui — library presentation scroll path (grid/list hosting, card widgets, thumbnail rendering, hover frame overhead).

## Notes
- Fresh worktree: `flutter gen-l10n` in `app/` before tests.
- Builder commits at green slices (named paths, never push).
- Harness honesty: widget-test frame metrics are build-cost proxies, not GPU raster times — state what the numbers do/don't prove in the report.
