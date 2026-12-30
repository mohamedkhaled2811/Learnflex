# Issue #145 summary — Player: true fullscreen with mpv-style idle mode

## What shipped

The player's fullscreen is now the real OS window fullscreen, toggled by
double-clicking the picture, and the idle state hides everything except the
video (title bar, header, feed, selection bar, control bar, pointer).

## Root causes found

- **Data** (`da1ae39`): `MediaKitVideoPlayer.setFullscreen` forwarded to
  media_kit_video's `defaultEnterNativeFullscreen` (its own method channel +
  `Utils.EnterNativeFullscreen`), which never touched window_manager's window
  state. The app hides its title bar through window_manager, so the window kept
  behaving as a framed window and window_manager's
  `onWindowEnterFullScreen`/`onWindowLeaveFullScreen` never fired — the app's
  own `TitleBar` therefore stayed on screen.
- **Domain** (`4e5bea4`): `ControlsCubit.fullscreen` only reflected the cubit's
  own requests (a window put in/out of fullscreen by the OS left the state
  stale, so Escape/F asked the wrong direction), and a refused fullscreen
  request left the optimistic state forever.

## Changes per layer

- **data** — new `PlayerWindow` seam (`app/lib/features/player/data/player_window.dart`)
  over `windowManager.ensureInitialized()` + `setFullScreen(bool)`;
  `MediaKitVideoPlayer.setFullscreen` delegates to it (injectable, defaults to
  `const PlayerWindow()`). window_manager owns the window across the app, so
  entering removes the OS frame and leaving restores the saved style/rect and
  maximized state. Tests: `app/test/features/player/data/player_window_test.dart` (2).
- **domain** — `ControlsCubit.syncWindowFullscreen(bool)` (window entered/left
  fullscreen outside the cubit: state takes the window's word, no engine call,
  counts as activity); `toggleFullscreen`/`leaveFullscreen` go through one path
  that cancels/re-arms the idle wait and rolls back to the confirmed window
  state when `setFullscreen` throws; closed guard on `toggleFullscreen`.
  `ControlsState.idle` getter (`!visible`) as the single name for cursor hiding;
  the five stored fields and `props`/`copyWith` unchanged. Contract recorded in
  `.factory/issues/145/contracts.md`. Tests: 6 new in
  `app/test/features/player/presentation/cubit/controls_cubit_test.dart`.
- **ui** (`e98db14`) — `GestureDetector` double-tap over the picture toggles
  fullscreen through `ControlsCubit.toggleFullscreen()` (only when a file is
  open); `MouseRegion.cursor` becomes `SystemMouseCursors.none` while
  `controls.idle`; `WindowListener` on the player forwards
  `onWindowEnterFullScreen`/`onWindowLeaveFullScreen` to
  `syncWindowFullscreen`; a `BlocListener<ControlsCubit, ControlsState>` mirrors
  `visible` into the new `titleBarShown` `ValueNotifier`
  (`app/lib/core/widgets/title_bar.dart`) so the app's own bar fades out
  (height kept, `ColorManager.bg`, `AppMotion.quick`, `IgnorePointer`) and
  returns with the chrome; the resume prompt hides with the chrome. Escape, F
  and the rest of the keyboard shortcuts are unchanged. Tests: 7 in
  `app/test/features/player/presentation/player_fullscreen_test.dart`.

## Verification

Read-only `factory-verify` (`.factory/issues/145/verify.md`): **PASS**.
`flutter analyze` → No issues found; `flutter test` → 778 passed. Diff stays
within the factory.yaml layer globs and the frozen contracts (only the recorded
additive `syncWindowFullscreen` and `idle`). Sidecar untouched → pytest N/A.
`7f36e1b..e98db14`: 10 files, 4 commits (data, domain, contracts doc, ui).

## UX triage

`.factory/ux/145/triage.md` — **BLOCKED** (environmental, not product): the
Windows debug build succeeded and the app launches, but the ux-analyzer
cognitive model slug `openrouter/meta/muse-ember-1.1:free` is withdrawn from
OpenRouter's free tier (HTTP 404 "This model is unavailable for free"), so all
three runs ended `provider-failure` / `model-failure` with zero findings.
0 CONFIRMED, 0 REJECTED, 0 DEFERRED — no findings were invented. The worktree
also needed `uv sync` in `sidecar/` (gitignored) for the exe to start; the
benchmark project.yaml still points at the main checkout, so a copy
`.factory/ux/145/project-wt145.yaml` pointed at the worktree build was used.

## Residual risks

- No UX/visual evidence for this change (see above); only analyze + tests.
- Real OS fullscreen, monitor changes and maximized-state restoration were not
  exercised on a live desktop (method channel mocked in tests).
- Windowed idle keeps the `kWindowCaptionHeight` band painted
  `ColorManager.bg` and hit-testable, so a pointer over that band does not wake
  the chrome (disclosed tradeoff; fullscreen unaffected).
- `titleBarShown` is a process-global `ValueNotifier` (presentation state
  outside Bloc), reset in the player's dispose post-frame callback.
- `setFullscreen` is `Future<void>` by contract, so a window failure rolls the
  state back silently rather than surfacing a message.
- Pre-existing small-window control-bar / selection-bar overflow (#135) is not
  addressed here.
