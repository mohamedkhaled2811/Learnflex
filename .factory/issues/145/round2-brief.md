# Issue #145 — correction round 2 (operator report, 2026-12-15)

PR #146 / branch `factory/issue-145-player-true-fullscreen-with-mpv-style-id`
at `ba433e0`. All three symptoms below were reported by the operator after the
round-1 work was labeled verified and merge-recommended.

## Reported symptoms (operator's words)

> it does go to fullscreen mode when I double click, but I expect it to come
> out when I double click again, which it doesn't, also escape button also
> doesn't get out, even closing the video and going back doesn't exit
> fullscreen, so the user is stuck in fullscreen mode.

The operator asks for the **best exit conditions** to be identified and
applied: the user must never be stuck in fullscreen.

## What the orchestrator checked at head (`ba433e0`) — evidence, not a diagnosis

- `PlayerScreen.dispose()` (`app/lib/features/player/presentation/player_screen.dart`)
  restores `titleBarShown` but never leaves fullscreen; nothing on the
  leave-the-player path (back button, route pop, closing the video) asks the
  window to leave fullscreen. A fresh route therefore starts with a
  `ControlsCubit` whose `fullscreen` is `false` while the real window is still
  fullscreen.
- `KeyboardShortcuts._run` (`app/lib/features/player/presentation/services/keyboard_shortcuts.dart`)
  returns early for the whole prewatch branch, so Escape does nothing while the
  pre-watch screen is showing; and while a text field has focus Escape only
  unfocuses (`return true` without reaching the `AppKeys.leave` action), so
  leaving fullscreen from the ask box needs another key.
- The fullscreen-exit path through the real window (`windowManager.setFullScreen`)
  is only exercised through `FakeVideoPlayer` in
  `app/test/features/player/presentation/player_fullscreen_test.dart`;
  no test or manual run asserts that the real windowed state comes back.
- Double-click-out is wired (`GestureDetector.onDoubleTap` →
  `ControlsCubit.toggleFullscreen()`), so the failure the operator sees is
  either the state the toggle reads or the window call it makes; root-cause it
  from code evidence, do not assume the existing wiring works.

## Exit conditions the phase must deliver

The set the operator asked for — the phase decides how, and may add any other
condition that is clearly expected of a video player:

1. **Double-click on the picture toggles**: entering, then leaving, back to the
   windowed window it was.
2. **Escape** leaves fullscreen from every player state: watching, pre-watch,
   and while a text field has focus.
3. **F** and the control-bar button keep toggling both ways.
4. **Leaving the player** — back to library, closing the video, route pop
   (including the OS/hardware back) — leaves fullscreen and restores the
   windowed window; no later screen inherits a fullscreen window.
5. **Any window-level fullscreen change outside the cubit** (OS shortcut, window
   manager) keeps the controls state truthful in both directions, so the next
   exit asks the right direction.
6. The fullscreen state can never end up believing the opposite of the real
   window: after every exit path, asking for the window's real fullscreen state
   and the cubit's `fullscreen` must agree.

## Constraints

- Same frozen contracts as round 1 (`.factory/issues/145/plan.md` contracts 1–5,
  `.factory/issues/145/contracts.md`).
- Layer ownership per `factory.yaml`: the ui phase edits only UI-globbed files
  (`app/lib/features/player/presentation/**` except `presentation/cubit/**`,
  `app/lib/core/widgets/**`, `app/lib/l10n/**`, `app/lib/*.dart`, and the
  matching tests). Cubit changes (`app/lib/features/player/presentation/cubit/**`)
  are domain-owned, window/data changes (`app/lib/features/player/data/**`)
  are data-owned: file `.factory/requests/<seq>-ui-to-<layer>-145-*.md` and
  continue with everything else.
- Bug-fix doctrine (`PROTOCOL.md`): reproduce first and keep the reproduction
  as a regression test, fix at the right level, adversarially try to
  re-reproduce, sweep side effects. Do not ship a workaround disguised as a fix.
- Design values from the managers, localized strings only, Bloc state.
- Verify: `flutter analyze` and `flutter test` from `app/`.
- UX/visual: no new visual design is intended; the ux-analyzer model slug is
  withdrawn from OpenRouter's free tier (round 1 triage), so no UX run is
  available for this round — say so in the report if it stays unavailable.
