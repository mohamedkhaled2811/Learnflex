# Issue #126 summary — Player controls auto-hide

## What shipped
While playing, overlay controls hide after 3s inactivity (mouse/keyboard). Reveal: mouse movement, any key down/repeat, pause (controls stay while paused). Phase 1 (domain): hide gate changed fullscreen→playing in ControlsCubit; cubit subscribes to engine state so pause from any call site shows/holds the bar; timer cancel-first exactly-once, close cancels timer+subscription. Phase 2 (ui): KeyboardShortcuts fires onKeyPressed() for down/repeat before shortcut gates (activity never swallowed); mouse wake() and bar opacity binding were already wired.

## Commits
- `0a2535e` domain: auto-hide while playing, keep while paused (+ request `4725ea5`)
- `8f1fbd5` ui: wire key activity into auto-hide

## Verification
Read-only verify PASS both phases: analyze clean; full suite 701 (phase 1) → 705 (phase 2), 0 failures. Key-up negation, unmapped-key, repeat, editable-focus, engine-driven pause, duplicate-report, and close-cancellation all covered by behavior tests.

## Decisions / risks (accepted)
- Windowed (non-fullscreen) hiding is intentional: operator wording had no fullscreen qualifier; pre-existing fullscreen-only gate replaced by playing gate.
- Cubit tests use short real timers (repo pattern); minor load-sensitive flake margin noted by verify, passes locally + CI.
- Keys pressed while another route covers the player also count as activity (harmless; literal "any key" acceptance).
- Buffering with playing=true still auto-hides (unspecified corner).
- No at-rest visual change (controls visible on open as before); no evidence captures needed.
