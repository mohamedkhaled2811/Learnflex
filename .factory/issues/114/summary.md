# Issue #114 — summary

Icon-only/unnamed controls gained accessible names. Semantics-only change, no visual change.

## Result

- Fix commit: see branch `factory/issue-114-icon-names` (hash in PR).
- Verify PASS: `flutter analyze` clean; full `flutter test` 660 passed, 1 failed =
  pre-existing #113-owned library hero test (base predates PR #118), no regressions.
- Push/PR: draft PR by orchestrator; merge stays human.

## What changed

- `ActionPill` (`core/widgets/glass.dart`): tooltip-only pills (no text label,
  e.g. vocabulary Delete) now expose the tooltip as the button's Semantics
  label. Labelled pills unchanged.
- Player timeline seek bar: bare `GestureDetector` → slider semantics
  (label from new `seek` l10n key EN/AR, value via existing `positionOf`
  format, ±5s increase/decrease mirroring the keyboard seek step and the
  existing `VolumeBar` pattern).
- New `accessible_names_test.dart`: CtlButton tooltip-on-button-node guard,
  tooltip-only pill name + tap, labelled pill unchanged, seek slider
  label/value/±5s effects.
- Audit outcome: all other icon-only controls already expose names
  (text labels, Semantics, or IconButton/CtlButton tooltips on the button
  node) — verified by semantics probes, left untouched.
- No visual change (verified from diff: only Semantics wrappers added).

## Residual risks (accepted LOWs from verify)

- `_seekStep` in timeline.dart duplicates the keyboard seek step constant
  (both 5s today); drift risk if one changes. Documented, not corrected.
- Icon-only pill test is a weak canary (`bySemanticsLabel` may match the
  pre-existing tooltip on base); product fix is correct by inspection.
- Arabic `seek` translation not native-reviewed.
- Possible follow-up outside this issue's scope: text-bearing custom tap
  targets without AT actions (e.g. waiting-card tap) — named alternatives exist.
