# Issue #125 summary — Hide Design Lab by default

## What shipped
Design Lab overlay gated at its only mount site (`LibraryScreen`): `bool.fromEnvironment('DESIGN_LAB')` const `designLabDefaultEnabled`, param default seam for tests (`LibraryScreen.designLabEnabled`); production caller (`app.dart`) passes nothing. Enable with `--dart-define=DESIGN_LAB=true` (documented at the gate in `library_screen.dart`). Mirrors existing `FOCUS_INDICATOR` pattern. Overlay/panel/theme code untouched; when enabled behavior is byte-identical.

## Commits
- `81d30a1` Hide Design Lab behind a developer dart-define (builder, green-slice commit flow)
- plan `c2d3857` (orchestrator)

## Verification
Final verify PASS: `flutter analyze` clean, full `flutter test` 695 passed (693 base + 2 new behavior tests: hidden-by-default incl. programmatic-open, enabled open/close loop). Hero test adapted minimally (`designLabEnabled: true`) to keep its overlay assertion. Evidence: same-fixture before/after local (.factory/evidence/125/), only delta = launcher pill gone; published on orphan branch `factory/evidence-125` (never committed to project branch).

## Residual risks (accepted)
- A global `--dart-define=DESIGN_LAB=true` invocation flips the default; the hidden-by-default test then fails loudly (intended alarm).
- `designLabEnabled` is a public widget param (test seam); no production caller passes true.
- Lab state consumers (LabSurface/app theme) remain live when disabled; no in-app UI flow can mutate state while disabled (info-level, per verify).
