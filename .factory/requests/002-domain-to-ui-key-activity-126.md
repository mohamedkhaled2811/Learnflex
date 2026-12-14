# 002 — domain to ui, issue #126 phase 2 wiring

From: factory-domain (phase 1, controls auto-hide state machine)
To: factory-ui (phase 2)

## Needed shape

Phase 1 froze this `ControlsCubit` contract (commit `b4ff42e`):

State (`ControlsState`, bind widgets to these):
- `visible` (bool, was already bound to opacity/IgnorePointer) — now false
  only after `hideAfter` of no activity while playing.
- `playing` (bool, new) — engine playing as last reported to the cubit.
- `fullscreen`, `loop`, `overBar` — unchanged.
- `ControlsCubit.defaultHideAfter` = 3s, behavior-owned wait in the cubit
  file; no design token needed.

Intent methods on `ControlsCubit`:
- `wake()` — mouse-movement activity. Already wired:
  `player_screen.dart` MouseRegion `onHover` calls it. No change needed.
- `onKeyPressed()` — **new, needs wiring (this request).** Call it for a key
  press (down and repeat; not key-up) so any key reshown + restarts the
  hide timer, whether or not the key maps to a shortcut.
- `setPlaying(bool)` — pause/play intent. **Ui does not need to call it:**
  the cubit subscribes to `VideoPlayerRepository.state` itself and forwards
  transitions, so pause from any call site (Space, play/pause button, A,
  pause-on-unknown, end of file) reshown and holds the bar. It exists as an
  explicit/test seam; calling it with the already-standing value is a no-op.
- `over(bool)` — unchanged, already wired on the bar's MouseRegion.

## Why

Domain phase cannot edit `presentation/services/keyboard_shortcuts.dart`
or `player_screen.dart` (ui globs). Without key wiring, "any key press
reshown" is unmet in the app even though the cubit implements it.

## Acceptance test

- Widget/service test: with the bar hidden while playing, a key press
  (including an unmapped key and a repeat) reshown it and it hides again
  after the wait; a key-up alone does not.
- Existing `keyboard_shortcuts_test.dart` passes; its stale comment about
  the timer arming "while fullscreen" (line ~145) updated to the
  playing-gated contract.
- Manual/UX: move mouse -> show; press any key -> show; press Space to
  pause -> show and stays; Space to play -> hides after 3s idle.
