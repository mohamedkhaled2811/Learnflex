# Issue #134 — Hide feed panel with controls on inactivity

Stacked on #130 (`factory/issue-126-player-autohide`): uses its frozen contract — `ControlsState.visible` (playing-gated auto-hide; paused pins visible) + reveal intents wake()/onKeyPressed().

## Goal (operator words)
Auto-hide should also hide the feed the same way (it currently stays visible occupying width next to the video).

## Acceptance criteria
- Feed panel hidden exactly when controls are auto-hidden (playing + inactive); visible whenever controls visible (incl. paused).
- Same reveal triggers (mouse move, any key, pause) restore it via the existing state — no second timer/state machine.
- Feed content/state preserved across hide/show (scroll, composer draft, entries).
- Video area reclaims freed space while hidden (layout per existing player patterns); restore on show without layout jumps beyond the panel toggle itself.
- Behavior tests at state/widget seams (coupled visibility, content preservation).

## Phases
1. ui — bind feed panel visibility to ControlsState.visible in player layout (+ tests). If binding needs cubit changes, file a request (contract is frozen by #130).

## Notes
- PR base: `factory/issue-126-player-autohide` (retarget to main after #130 merges), same stacking pattern as #123/#124.
- Fresh worktree: `flutter gen-l10n` in `app/` before tests.
- Builder commits at green slices (named paths, never push).
