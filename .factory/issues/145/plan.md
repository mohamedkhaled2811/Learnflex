# Issue #145 — Player: true fullscreen with mpv-style idle mode

## Symptom (operator words)

During playback the idle mode makes parts of the UI invisible until there is
activity, but it is not true fullscreen: the window frame/title bar and other
chrome are still there, and parts of the UI just vanish while the app keeps
behaving like a normal window.

## What is wanted

- True fullscreen playback (mpv-like): double-click the video to enter, again to
  leave and return to the previous windowed state. Maximize handled sensibly.
  The fullscreen state hides the OS title bar (and the app's own bar).
- Idle like mpv: while playing and the user is idle, everything except the video
  hides (title bar, controls, feed panel, header, cursor where supported) until
  activity. Any mouse/keyboard activity brings the chrome back; it hides again
  after the idle timeout.
- Escape and the existing keyboard controls still work (exit fullscreen, playback).
- Repo rules: design values from managers, localized strings only, Bloc state,
  feature layering, green `flutter analyze` / `flutter test`.

## Prior art on main

- #134: feed panel follows `ControlsState.visible`.
- #137: header + selection bar follow `ControlsState.visible`.
- `ControlsCubit` owns fullscreen state and the single auto-hide timer
  (`hideAfter`, default 3 s). `ControlsState.visible` is the single source of
  truth for "chrome on screen".
- `MediaKitVideoPlayer.setFullscreen` currently forwards to media_kit_video's
  `defaultEnterNativeFullscreen` / `defaultExitNativeFullscreen`.
- `window_manager` ^0.5.2 is already a dependency; `core/widgets/title_bar.dart`
  uses `TitleBarStyle.hidden` + a `WindowListener` that hides the app's own
  `TitleBar` on `onWindowEnterFullScreen` / `onWindowLeaveFullScreen`.

## Frozen contracts

1. `VideoPlayerRepository.setFullscreen(bool fullscreen)` — signature unchanged
   (`app/lib/features/player/domain/repositories/video_player_repository.dart`).
   No new repository methods are required; if the data layer believes one is
   needed it files `.factory/requests/` instead of inventing one.
2. `ControlsState` keeps all five existing fields with their meaning:
   `fullscreen, loop, playing, visible, overBar`. `visible` stays the single
   source of truth for the whole chrome (header, feed, control bar, selection
   bar, cursor, title bar). Any added field must be additive with a default and
   recorded in `.factory/issues/145/contracts.md` by the domain phase so the
   ui phase can read it.
3. `ControlsCubit` public API keeps `toggleFullscreen()`, `leaveFullscreen()`,
   `wake()`, `onKeyPressed()`, `over(bool)`, `setPlaying(bool)`, `cycleLoop()`.
   Double-click toggles via `toggleFullscreen()`.
4. Fullscreen drivers: the data layer owns putting the real OS window in/out of
   fullscreen (so the OS title bar and the app's `TitleBar` chrome are gone and
   exiting restores the previous windowed state); the ui layer owns double-click
   on the video, cursor hiding while idle, and any presentation wiring.
5. l10n: no new user-visible string is required; if one is needed it goes to
   both `app_en.arb` and `app_ar.arb` and is regenerated with `flutter gen-l10n`.

## Phases

1. **domain** — `factory-domain`. Owns
   `app/lib/features/player/presentation/cubit/controls_state.dart`,
   `controls_cubit.dart`, `app/test/features/player/presentation/cubit/controls_cubit_test.dart`.
   Deliver: whatever state-level/idle-timer change the issue needs (idle chrome
   state, fullscreen bookkeeping); write the final field list to
   `.factory/issues/145/contracts.md`.
2. **data** — `factory-data`. Owns
   `app/lib/features/player/data/media_kit_video_player.dart` (+
   `app/test/features/player/data/**`, `app/test/support/fake_video_player.dart`
   only if the port contract forces it — it does not). Deliver real window
   fullscreen for `setFullscreen(bool)`.
   Runs in parallel with phase 1: contracts frozen, owned files disjoint.
3. **ui** — `factory-ui`. Owns
   `app/lib/features/player/presentation/player_screen.dart`,
   `app/lib/features/player/presentation/widgets/**`,
   `app/lib/core/widgets/title_bar.dart`, `app/lib/l10n/**`,
   `app/test/features/player/presentation/**`. Deliver double-click toggle,
   cursor hiding on idle, and chrome that hides completely in the idle state.
   Runs after 1 and 2.
4. **verify** — `factory-verify`, read-only: `flutter analyze`, `flutter test`
   from `app/` (sidecar pytest N/A — no `sidecar/**` file touched).
5. **ux-triage** — UI files are touched, so the `player` scenario runs after
   verify PASS.
6. **commit + push + PR** — orchestrator commits `.factory/` artifacts, pushes
   `factory/issue-145-player-true-fullscreen-with-mpv-style-id`, opens a draft
   PR.

## Correction round 2 (orchestrator, after operator report)

The operator reported the player goes fullscreen on double-click but cannot be
left: a second double-click, Escape, and closing the video/going back all
leave the window stuck in fullscreen. The full brief, the evidenced gaps at
head and the exit conditions the phase must deliver are in
`.factory/issues/145/round2-brief.md`. The round-1 verify verdict is void from
the first correction commit; the phase list is one UI correction phase, then
`factory-verify` again (and a domain/data increment only if a `.factory/requests/`
file says so). Contracts 1–5 are unchanged.

## Verify commands

- `flutter analyze` (cwd `app`)
- `flutter test` (cwd `app`)
- sidecar pytest: not applicable (no sidecar change)

## Reuse scan (existing symbols, do not recreate)

- `ControlsCubit` / `ControlsState` (auto-hide timer, `visible`, `fullscreen`).
- `AppKeys.fullscreen`, `AppKeys.leave` (`core/input/shortcuts_manager.dart`).
- `window_manager` package (`setFullscreen`, `WindowListener`,
  `TitleBarStyle.hidden`) — already used in `core/widgets/title_bar.dart`.
- `AppMotion.quick` for any fade; `ColorManager` / `AppSize` / `AppRadii` /
  `AppIcons` for any visual value.
- `FakeVideoPlayer` (`app/test/support/fake_video_player.dart`) for tests.
