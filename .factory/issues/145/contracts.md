# Issue #145 — domain contracts (frozen by the domain phase)

Read this before touching `player_screen.dart`, `widgets/**`, `core/widgets/title_bar.dart`.
Everything here is additive to the plan's frozen contracts; nothing in the plan changed.

## `ControlsState` — final field list

File: `app/lib/features/player/presentation/cubit/controls_state.dart`

| Member | Type | Default | Meaning |
| --- | --- | --- | --- |
| `fullscreen` | `bool` | `false` | The window is fullscreen. Follows the real window, not only our own requests (see `syncWindowFullscreen`). |
| `loop` | `LoopRange` | `LoopRange.none` | Where the A-B loop stands. Unchanged. |
| `playing` | `bool` | `false` | The engine is playing, as last reported. While false the chrome never hides. |
| `visible` | `bool` | `true` | **Single source of truth for the whole chrome**: title bar, header, feed panel, selection bar, control bar, and the pointer. |
| `overBar` | `bool` | `false` | The pointer is over the control bar, which keeps the chrome on screen. |
| `idle` (getter) | `bool` | — | `!visible`. True exactly when the chrome is off screen because the user has been idle through `hideAfter` while playing. Use this, not `!state.visible`, for cursor hiding. |

No new stored field was added: `props` and `copyWith` are unchanged. The getter has no
effect on equality.

## `ControlsCubit` — public API

File: `app/lib/features/player/presentation/cubit/controls_cubit.dart`

Kept (plan contract 3):

- `ControlsCubit(VideoPlayerRepository player, {Duration hideAfter = defaultHideAfter})`
  — `defaultHideAfter` stays `Duration(seconds: 3)`.
- `void wake()` — pointer movement: show the chrome, restart the wait.
- `void onKeyPressed()` — same for a key press.
- `void over(bool over)` — pointer enters (`true`)/leaves (`false`) the control bar.
- `void setPlaying(bool playing)` — engine playing/paused.
- `void cycleLoop()` — A, then B, then clear.
- `Future<void> toggleFullscreen()` — double-click on the video, the `F` key, the button.
  Now a no-op once the cubit is closed.
- `Future<bool> leaveFullscreen()` — Escape. `true` when there was a fullscreen to leave.

Added:

- `void syncWindowFullscreen(bool fullscreen)` — **new, for the ui phase.** The real window
  entered or left fullscreen by a route other than this cubit (the OS's own key, the window
  manager, a native fullscreen exit). The state takes the window's word, the engine is asked
  for nothing, and the change counts as activity (chrome back, idle wait restarted).

  Wire it wherever the window's own fullscreen events are already observed, e.g. the existing
  `WindowListener` in `core/widgets/title_bar.dart` or the player screen:

  ```dart
  windowManager.addListener(listener);   // already done for TitleBar
  @override void onWindowEnterFullScreen() => controls.syncWindowFullscreen(true);
  @override void onWindowLeaveFullScreen() => controls.syncWindowFullscreen(false);
  ```

  Optional but recommended: without it, a fullscreen entered/left outside the cubit leaves
  `state.fullscreen` stale, so `F`/Escape then ask for the wrong direction. Calling it with
  the value the state already holds is harmless (it is still activity).

Behaviour guarantees the ui can rely on:

- `toggleFullscreen()` and `leaveFullscreen()` emit the new `fullscreen` **synchronously**
  (before awaiting the engine), so the chrome answers the request in the same frame.
- Both cancel the pending idle wait before asking the engine and restart it after, so the
  chrome cannot hide mid-transition and always comes back afterwards.
- If the engine's `setFullscreen` throws, the cubit swallows the error and falls back to the
  window state it last confirmed (no exception escapes `toggleFullscreen()` — safe for
  `unawaited(...)`); `state.fullscreen` is then the truth.
- Idle hiding is unchanged: only while `playing` and not `overBar`; pausing pins the chrome
  visible; any activity (`wake`, `onKeyPressed`, `over(false)`, engine playing transitions,
  a fullscreen change, `syncWindowFullscreen`) shows the chrome and restarts `hideAfter`.
- In fullscreen the same single `visible` flag governs everything: `idle == true` means the
  video alone is on screen, so the ui hides the app's `TitleBar`, header, feed, selection bar,
  control bar and the pointer from that one condition.

## Unchanged, out of the domain layer

- `VideoPlayerRepository.setFullscreen(bool)` signature (plan contract 1) — the data phase
  makes the real OS window fullscreen and restores the previous windowed state.
- No l10n key was added or needed (plan contract 5).
