# Issue #128 — Playback position: revise last-played save rules

## Goal (operator words)
Navigating to a video doesn't update the last played position unless Resume was pressed or the X on the resume card was pressed. Revise the rules to find the best rules possible.

## Acceptance criteria
- Chosen rules documented in the phase report (when position is written/cleared across: open, play, pause, seek, close/leave player, Resume, Start over, resume-card X clear) — reviewed as a design decision at PR time.
- Invariant: saved position always reflects where the user actually stopped watching (or cleared state after Start over / X), without requiring explicit Resume/X presses.
- Previously broken path covered by test: open + watch + leave (no Resume, no X) updates saved position.
- Domain-level tests over the rules (events -> saved position outcomes), incl. Start over and X-clear semantics.
- Library resume surfaces (hero/card/in-progress) read the same saved state — no divergent second source.

## Phases
1. domain — position-save rules in player/library domain + tests. If persistence needs a sidecar/endpoint change, file a cross-boundary request (data phase scheduled by orchestrator).
2. ui (if needed) — resume prompt/card affordances aligned to the frozen rules.

## Surfaces (starting points)
- Player playback state/cubits, library resume surfaces, existing position persistence port/read model.

## Notes
- Fresh worktree: `flutter gen-l10n` in `app/` before tests; sidecar `uv sync` only if launching the app.
- Builder commits at green slices (named paths, never push).
