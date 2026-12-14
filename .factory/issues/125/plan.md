# Issue #125 — Hide Design Lab from default UI (developer-enableable)

## Goal (operator words)
Since we are now improving the design based on the default values of Design Lab, hide it for now; developers should still be able to enable it later if needed.

## Acceptance criteria
- Design Lab overlay/entry point not reachable through any normal in-app UI flow by default.
- Developer-only enable mechanism exists (implementer's choice following existing repo developer-toggle patterns); enable path documented in code at the gate.
- When enabled, lab behaves exactly as today (panel, theme reseating, reset/copy-values).
- When disabled, nothing else changes (theming, library screen, all surfaces render as today).
- Design lab code/state kept; behavior-level tests for hidden-by-default and enabled states.
- No other UI changes.

## Surfaces (starting points, not a prescribed design)
- Entry: `DesignLabOverlay` mounted in `library_screen.dart`; open button inside `core/design/lab/design_lab_panel.dart`.
- State/consumers: `core/design/lab/design_lab.dart`, `app.dart`, `lab_surface.dart`, `library_hero.dart`.
- Primary owned files: feature presentation (`library_screen.dart`, library widgets/tests). `core/design/lab/**` is outside ui globs — if the gate must live there, file a request or note it; orchestrator decides.

## Phases
1. ui — implement gate + tests, commit at green slices.
2. verify — read-only, full suite.

## Notes
- Fresh worktree: run `flutter gen-l10n` in `app/` before tests; sidecar `uv sync` only needed to launch the app.
- New commit flow: builder commits at green logical slices (named paths, never push).
