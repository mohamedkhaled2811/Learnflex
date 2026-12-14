# Issue #137 — Hide header chrome on inactivity auto-hide

Base: current main (includes #130 controls auto-hide + #134 feed hide). Frozen contract: `ControlsState.visible` single-source visibility (playing+inactive → hidden; mouse/key reveal; pause pins visible).

## Goal (operator words)
It should also hide this [top header: back, vocabulary toggle, title + subtitle lines] — basically hide all the app UI while the video is playing.

## Acceptance criteria
- Header row hidden iff controls/feed hidden; visible whenever they are (incl. paused).
- Single source: bind to existing ControlsState.visible — no new timer/state.
- Subtitles (lesson content) remain visible; subtitle rendering unchanged.
- Visible-state geometry/insets identical to today.
- Coupled-visibility behavior tests + responsive-duty small-size check for touched header area.

## Phases
1. ui — bind header visibility in player_screen (+ tests). Cubit changes (out of globs) → request file instead.

## Notes
- Fresh worktree: `flutter gen-l10n` in `app/` before tests; sidecar `uv sync` only to launch app.
- Builder commits at green slices (named paths, never push).
