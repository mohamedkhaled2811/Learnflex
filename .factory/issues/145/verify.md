# Issue #145 — verify report (factory-verify, read-only)

**VERDICT: PASS** (no blocking findings; 5 low/informational notes)

Fixed point: `7f36e1b..e98db14` (branch `factory/issue-145-player-true-fullscreen-with-mpv-style-id`)
Commits: `da1ae39` (data: fullscreen through window_manager), `4e5bea4` (domain: controls
cubit fullscreen bookkeeping), `b4d8630` (domain contracts doc), `e98db14` (ui: double-click
fullscreen + mpv-style idle window).

## 1. Verify commands

| Command | cwd | Result |
| --- | --- | --- |
| `flutter analyze` | `app` | PASS — `No issues found! (ran in 4.1s)`, exit 0 |
| `flutter test` | `app` | PASS — `+778: All tests passed!`, exit 0 |
| `uv run pytest` | `sidecar` | N/A — diff touches no `sidecar/**` file (`git diff --stat 7f36e1b..HEAD`: 10 files, all under `app/` + `.factory/`) |

## 2. Scope / globs / contracts

Files changed (10) and owning globs (`factory.yaml`):

- `app/lib/features/player/data/media_kit_video_player.dart`, `data/player_window.dart`, `app/test/features/player/data/player_window_test.dart` → **data** ✓
- `app/lib/features/player/presentation/cubit/controls_cubit.dart`, `controls_state.dart`, `app/test/features/player/presentation/cubit/controls_cubit_test.dart` → **domain** ✓ (no ui-layer file touched cubit/state)
- `app/lib/core/widgets/title_bar.dart`, `app/lib/features/player/presentation/player_screen.dart`, `app/test/features/player/presentation/player_fullscreen_test.dart` → **ui** ✓
- `.factory/issues/145/contracts.md` → artifact written by the domain phase as the plan directs.

Contract conformance: `VideoPlayerRepository.setFullscreen(bool)` unchanged; `ControlsState`
keeps its five fields and adds only the documented `idle` getter (`controls_state.dart`,
`props`/`copyWith` untouched); `ControlsCubit` keeps its API and adds only the recorded
`syncWindowFullscreen(bool)`. No l10n file touched (plan contract 5) and no new user-visible
string is introduced. `title_bar.dart` uses `ColorManager.bg`, `AppMotion.quick`,
`kWindowCaptionHeight` — no hand-written design values in the diff.

## 3. Acceptance behaviours (evidence)

- Double-click toggles only with a file open — `player_screen.dart:632-640`
  (`onDoubleTap: session.path == null ? null : …toggleFullscreen()`); tests
  `double-clicking the picture enters fullscreen and again leaves it`,
  `double-clicking with no picture open leaves the window alone`.
- Leaving restores the prior windowed state — data path is `windowManager.setFullScreen`
  (`player_window.dart:14-16`); the plugin saves/restores frame, style and `IsZoomed`
  (`window_manager-0.5.2/windows/window_manager.cpp:580-587`). Test:
  `entering/leaving fullscreen puts the OS window in/out of fullscreen`.
- OS + app title bar hidden in fullscreen and while idle — app bar: existing
  `fullscreen` → `SizedBox.shrink()` and new `titleBarShown` fade (`title_bar.dart:65-76`),
  driven by the player's `BlocListener` (`player_screen.dart:615`); OS bar:
  `TitleBarStyle.hidden` + window_manager fullscreen. Tests:
  `the app title bar leaves with the chrome and comes back with it`,
  `leaving the player gives the app title bar back`.
- Cursor hidden while idle — `player_screen.dart:626-628`
  (`cursor: controls.idle ? SystemMouseCursors.none : MouseCursor.defer`); test
  `the pointer is hidden while the chrome is idle, and back with it`.
- Any activity returns chrome — `MouseRegion.onHover → wake()` (`player_screen.dart:624`),
  `KeyboardShortcuts.onKey` calls `controls.onKeyPressed()` on KeyDown/Repeat
  (`keyboard_shortcuts.dart:87-88`), `syncWindowFullscreen` counts as activity.
- Escape / F and playback keys unchanged — `keyboard_shortcuts.dart:125,131`
  (`AppKeys.fullscreen → toggleFullscreen()`, `AppKeys.leave → leaveFullscreen()`).
- Nothing else of the chrome stays during idle — header, resume prompt, selection bar, feed
  panel gated on `controls.visible`; control bar fades with `IgnorePointer`. `SubtitleOverlay`
  and `PreWatch` stay by design (content, as in mpv; plan lists title bar/controls/feed/header/
  cursor only).

## 4. Findings (none blocking)

1. **Low — ui/ux-triage**: no local visual evidence. `.factory/evidence/` does not exist, so
   no same-method before/after captures for this UI change. No PNG/evidence file is committed
   to the branch (`git diff --stat | grep -iE 'png|jpg|evidence'` → none), which is correct.
   Plan phase 5 (ux-triage, `player` scenario) is the scheduled capture point.
2. **Low — ui**: in *windowed* idle the app title bar keeps its `kWindowCaptionHeight` strip
   painted `ColorManager.bg` and does not forward pointer events (`title_bar.dart:66-76`,
   `ColoredBox` + `IgnorePointer`), so a solid band stays above the video and moving the
   pointer into that strip does not wake the chrome. Disclosed tradeoff (no layout jump); the
   cursor also stays the default arrow over that strip. Fullscreen is unaffected
   (`SizedBox.shrink()`).
3. **Low — ui**: `titleBarShown` (`title_bar.dart:31`) is a process-global mutable
   `ValueNotifier`, i.e. presentation state outside Bloc, reset only in the player screen's
   `dispose` post-frame callback (`player_screen.dart:163-166`). Two stacked player routes
   would let the older one's dispose clear the newer one's flag; not reachable with the
   current single-route player.
4. **Info — domain**: `syncWindowFullscreen` also fires for fullscreen changes the cubit
   itself requested (window_manager emits enter/leave), so each toggle triggers one extra
   `_activity()`. Harmless (state already equal, hide wait restarted), covered by tests.
5. **Info — evidence gap**: no builder report is on disk under `.factory/issues/145/`, so no
   recorded red output for the canary. By inspection the new tests discriminate: they
   reference `titleBarShown` and `ControlsCubit.syncWindowFullscreen`, neither of which exists
   at `7f36e1b`, and the base player screen has no double-click handler and no cursor control.
   Small-window overflow evidence is also absent; the new widget test pumps at 800x600 only
   (Flutter surfaces overflow as a test error), and the touched layout geometry did not shift.

## 5. Test doctrine / commit hygiene

New tests (7 in `player_fullscreen_test.dart`, 2 in `player_window_test.dart`, 20 total in
`controls_cubit_test.dart`) assert cubit state, engine method-channel calls, active cursor and
the title-bar notifier — behaviour, not widget presence/ancestry/geometry/style. Commit log:
four focused commits with intent-stating subjects, one logical change each, no WIP/fixup noise,
no `.factory/evidence` binaries.

## 6. Residual risks (not verifiable here)

- Real OS fullscreen, monitor-change behaviour and true maximized-state restoration could not
  be exercised on this machine (headless `flutter test` only mocks the `window_manager`
  channel); the plugin source is the evidence for restoration.
- Pointer capture and `SystemMouseCursors.none` support differ per platform (macOS/Windows);
  the cursor test asserts the Flutter-level request, not the compositor's rendering.
- Whether the OS delivers keyboard focus to the fullscreen window while the chrome is idle
  (so the first Escape/`F` lands) is untested outside an interactive desktop.
