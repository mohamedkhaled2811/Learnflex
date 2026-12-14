# Issue #126 — Player: auto-hide controls after inactivity

## Goal (operator words)
Hide the video controls after a while of inactivity (they hide large parts of the video). Moving the mouse, pressing any key, or pausing the video shows them again.

## Acceptance criteria
- While playing: controls hide after an inactivity period (no mouse movement, no key presses).
- Mouse movement reveals controls.
- Any key press reveals controls.
- Pausing reveals controls; controls remain available while paused.
- Playback, shortcuts, and other player behavior unchanged.
- Show/hide state behavior covered by cubit/logic tests (fake timers).

## Phases
1. domain — autohide state machine in the controls cubit layer (timer, activity/pause inputs, visibility state) + tests. Freeze the state contract in the report.
2. ui — bind widgets to the contract (visibility/opacity of overlay controls) + widget-level behavior tests.

## Surfaces (starting points)
- Player feature presentation + its cubit (`presentation/cubit/**` is domain-owned), controls overlay widgets.
- Existing wake/activity plumbing in the controls layer is the starting point for diagnosis.

## Notes
- Fresh worktree: `flutter gen-l10n` in `app/` before tests.
- Builder commits at green slices (named paths, never push).
