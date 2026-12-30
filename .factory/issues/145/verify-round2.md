# Verify — Issue #145, correction round 2 (factory-verify, read-only)

**STATUS: PASS**

- Fixed point verified: `ba433e0..bb9c83f` (`a312c66`, `bb9c83f`) on
  `factory/issue-145-player-true-fullscreen-with-mpv-style-id`.
- Worktree: `D:\Projects\Learnflex-wt-145`
- Role: read-only verification. No product file was edited, staged or committed.
- Memory: `MEMORY: unavailable` — the Hindsight tools are not exposed in this
  session; findings come from `.factory/` artifacts, the diff and command output.

## 1. Verify commands (exact results)

| Command | cwd | Result |
| --- | --- | --- |
| `flutter analyze` | `app/` | **PASS** — `Analyzing app...` / `No issues found! (ran in 3.4s)` |
| `flutter test` | `app/` | **PASS** — `00:12 +788: All tests passed!` (788 passed, 0 failed; includes the design-token, icon, border, shadow, blur, key, path, architecture and ARB guards) |
| `uv run pytest` | `sidecar/` | **N/A** — `git diff --name-status ba433e0..HEAD` touches no `sidecar/**` file |

## 2. Scope and layer ownership

`git diff --name-status ba433e0..HEAD` (7 files, all inside ui globs of `factory.yaml`):

- `M app/lib/core/widgets/title_bar.dart` → `app/lib/core/widgets/**` (ui)
- `M app/lib/features/player/presentation/player_screen.dart` → `app/lib/features/*/presentation/**` (ui)
- `M app/lib/features/player/presentation/services/keyboard_shortcuts.dart` → same glob (ui, not under the denied `presentation/cubit/**`)
- `A app/lib/features/player/presentation/services/window_fullscreen.dart` → same glob (ui)
- `A app/test/features/player/presentation/fake_window.dart` → `app/test/features/*/presentation/**` (ui)
- `M app/test/features/player/presentation/player_fullscreen_test.dart` → same glob (ui)
- `M app/test/features/player/presentation/services/keyboard_shortcuts_test.dart` → same glob (ui)

Nothing in `sidecar/**`, `shared/schemas/**`, `**/presentation/cubit/**`, `**/domain/**`,
`**/data/**`, `core/di/**`. No evidence PNGs in the diff. Frozen contracts 1–5 and
`.factory/issues/145/contracts.md` are untouched: no new cubit API is required, only
the already-frozen `syncWindowFullscreen`, `leaveFullscreen`, `toggleFullscreen`.

Working tree note: `.factory/issues/145/plan.md` is modified and
`round2-brief.md` + `.factory/ux/145/*` are untracked — orchestrator artifacts only,
none inside `app/`, none part of the verified diff.

## 3. Exit conditions (round2-brief.md)

1. **Double-click toggles both ways** — PASS. `player_screen.dart:653` → `windowFullscreen.toggle()`
   (`window_fullscreen.dart:43-48`): `sync()` (asks `windowManager.isFullScreen()`), then
   `_controls.toggleFullscreen()`, then `sync()` again. The direction therefore follows the real
   window, not the cubit's belief. Covered by the session's existing double-click test plus
   `'a window that is already fullscreen comes out on the next double-click'`
   (`player_fullscreen_test.dart:280-291`).
2. **Escape from every player state** — PASS. `keyboard_shortcuts.dart:96-106` handles
   `AppKeys.leave` *before* the typing guard and *before* the pre-watch branch: it unfocuses a
   text field when one has focus and calls `windowFullscreen.leave()` in every state; repeat
   presses are ignored. Covered by `'Escape leaves fullscreen from the pre-watch screen'`
   (`player_fullscreen_test.dart:334-346`), `'Escape leaves fullscreen the controls never heard
   of'` (`:388-398`) and `'Escape leaves fullscreen from the ask box being typed in'`
   (`keyboard_shortcuts_test.dart:334-347`).
3. **F and the control-bar button both ways** — PASS. `keyboard_shortcuts.dart:130` and
   `player_screen.dart:906-907` both call `windowFullscreen.toggle()`. Covered by `'F turns the
   window over both ways'` (`keyboard_shortcuts_test.dart:364-375`) and `'the control bar button
   turns the window over both ways'` (`player_fullscreen_test.dart:348-364`).
4. **Leaving the player leaves fullscreen** — PASS. `player_screen.dart:170-187` `dispose()`
   stops the listener and calls `unawaited(_controls.leaveFullscreen())` (emits and calls
   `setFullscreen(false)` synchronously before its first await, so the request is out before the
   `BlocProvider` closes the cubit); `openVocabulary` (`:455-461`) leaves first, so the route
   pushed over the player does not inherit fullscreen. Back-to-library and hardware/route pop all
   end in `dispose`. Covered by `'leaving the player leaves the windowed window behind'`
   (`player_fullscreen_test.dart:317-330`) and `'a screen put over the player does not inherit
   its fullscreen'` (`:366-378`).
5. **Window-level changes keep the state truthful** — PASS. `WindowFullscreen` mixes
   `WindowListener` (`window_fullscreen.dart:14, 33-38, 56-59`), registered in the player's
   `initState` (`player_screen.dart:154`) and removed in `dispose`. Both
   `onWindowEnterFullScreen` and `onWindowLeaveFullScreen` re-query the window and hand the
   answer to the cubit, so a missing or stale event cannot leave the opposite belief. Covered by
   `'the window fullscreen entered from outside reaches the controls, without asking the engine'`
   and `'a window event the window no longer agrees with leaves the controls where the window
   really is'` (`player_fullscreen_test.dart:293-322`). `TitleBar` takes the same word
   (`title_bar.dart:60-76`) so the app's own bar cannot be stuck away.
6. **Real window state and `ControlsState.fullscreen` agree** — PASS on every exit path the
   code exercises: `toggle()` and `leave()` sync before and after the request; the window-event
   listener syncs; `dispose()` leaves through the path that emits `false` before awaiting the
   window. The new fake window (`test/.../fake_window.dart`) models the real method channel
   (`isFullScreen` / `setFullScreen`), and the tests assert `controls.state.fullscreen ==
   window.fullscreen` after the toggle, the button, and Escape.

## 4. Findings (severity-ordered)

1. **Low — ui — `app/lib/core/widgets/title_bar.dart:60-76`**: the new `_takeWindowFullscreen()`
   path has no direct regression test. `TitleBar` is never pumped in `app/test/` (only
   `titleBarShown` is asserted, `player_fullscreen_test.dart:441-464`), so the change in commit
   `bb9c83f` — and the commit message's claim that `window_manager` omits `leave-full-screen`
   when restoring from a maximized window — is unverified by any test. Consequence: a regression
   in the bar's fullscreen response would not fail `flutter test`. Not blocking for the
   operator's exit conditions (which the player path satisfies), but it is untested UI
   behaviour added this round.
2. **Low — ui — `app/test/features/player/presentation/player_fullscreen_test.dart:338`**: the
   pre-watch Escape case pumps at `Size(1280, 800)` while every other new case pumps at
   `800x600`, with no comment giving the reason. The sibling file documents an existing 800 px
   overflow (`player_header_visibility_test.dart:268-270`). If a pre-watch render overflows at
   800x600, that is pre-existing (this round changes no layout) and not a defect of this diff,
   but the larger size hides the question rather than recording it. Consequence: no
   small-window overflow evidence for the pre-watch surface in this round.
3. **Info — ui — `app/lib/features/player/presentation/player_screen.dart:154`**: `WindowFullscreen`
   starts listening but never syncs once on mount. If the window is already fullscreen when the
   player route opens (e.g. an OS shortcut used in the library), `ControlsState.fullscreen`
   starts `false` and the control-bar icon reads "enter fullscreen" until the first `F`/Escape/
   double-click — each of which syncs first, so the first exit still asks the right direction.
   Cosmetic only; no stuck-in-fullscreen path.
4. **Info — ui — `app/lib/features/player/presentation/player_screen.dart:171-176`**: `dispose()`
   leaves via `_controls.leaveFullscreen()` rather than `windowFullscreen.leave()`. The comment
   explains why (an `await sync()` could outlive the cubit); the cost is that dispose leaves only
   a fullscreen the cubit knows about. The window listener plus necessarily-sync-before-request
   paths close the realistic gap; noted as a residual, not a defect.
5. **Info — process**: no round-2 builder report is on disk in `.factory/issues/145/` (only
   `summary.md` and the void round-1 `verify.md`), so no recorded red output for the canary. By
   inspection the new assertions do discriminate: at `ba433e0` `window_fullscreen.dart` and
   `fake_window.dart` do not exist and `KeyboardShortcuts` has no `windowFullscreen` parameter,
   so the changed tests cannot compile at base; behaviourally, `'a window that is already
   fullscreen comes out on the next double-click'`, `'leaving the player leaves the windowed
   window behind'`, `'Escape leaves fullscreen from the pre-watch screen'`,
   `'Escape leaves fullscreen from the ask box being typed in'` and `'Escape leaves fullscreen
   the controls never heard of'` each assert an outcome the base code does not produce.
6. **Info — commit scope**: `bb9c83f` (`core/widgets/title_bar.dart`) goes slightly beyond the
   literal text of exit conditions 1–6, but stays inside the ui glob, has no visual redesign,
   and is the direct companion of condition 5 ("controls state truthful") plus the operator's
   "stuck in fullscreen" report. No unrelated change and no scope creep observed elsewhere.
7. **Info — UX**: no UX/visual evidence exists (`.factory/evidence/145/` absent) and the
   round2-brief records that the ux-analyzer model slug is withdrawn from OpenRouter's free
   tier. No new visual design is intended by this round, so this is consistent with the brief.

## 5. Bug-fix doctrine audit

- Reproduction kept as regression coverage: yes — the fake window channel is a stable
  reproduction surface, and the new tests pin each operator symptom (window already fullscreen →
  double-click out; Escape at pre-watch; Escape in a typed field; leaving the player; a window
  event that disagrees with the window).
- Root cause evidenced: partially — the commit messages state the root cause (state only
  reflected what the cubit last asked; window events alone are insufficient), matching the
  round2-brief's evidenced gaps; there is no separately recorded red run (finding 5).
- Fix at the right level: yes. `WindowFullscreen` is a single presentation seam that every UI
  fullscreen request and the window's own events flow through, so the direction can no longer
  be asked from a belief that disagrees with the window — a class fix rather than a per-site
  patch. It reads through the frozen cubit API only (`syncWindowFullscreen`,
  `toggleFullscreen`, `leaveFullscreen`), adding no cubit or data API.
- Adversarial re-reproduction: covered in the tests (window fullscreen entered with the cubit
  unaware; a stale window event; a window event that disagrees with the window; Escape with a
  fullscreen the cubit never heard of).
- No disguised workaround: `dispose()`'s non-syncing leave is disclosed in a comment with its
  reason (finding 4).
- Dead code / orphans: none — `PlayerScreen`'s old `WindowListener` overrides and the
  `window_manager` import were removed with the move to `WindowFullscreen`; `KeyboardShortcuts`
  still uses `controls.onKeyPressed()`; `flutter analyze` reports no unused imports or symbols.

## 6. Testing doctrine

The new tests assert behaviour: cubit state, the fake window's real fullscreen flag, the engine's
method-channel calls, `titleBarShown`, and user-visible semantics via `find.byTooltip(l10n.*)`.
No test asserts widget presence, ancestry, geometry or style properties of a layout under test.
`WindowedPlayer` and `FakeWindow` live in a shared test support file and are behaviour fakes, not
golden/pumping fixtures. Localized strings are read from `AppLocalizations`; no hard-coded copy
or design value was added.

## 7. Commit hygiene

- `a312c66` "Give the player a way out of fullscreen from the window it really is" — one logical
  change (the seam, its wiring, and the Escape coverage), body states intent and the tests added.
- `bb9c83f` "Take the window's word for its own fullscreen in the app title bar" — one logical
  change, body states intent.
- No WIP/fixup noise, no evidence binaries, no `.factory/` artifacts committed, nothing pushed
  by this verify phase.

## 8. Unresolved / not verifiable here

- Real OS fullscreen on a live desktop (window_manager `isFullScreen` / `setFullScreen` and its
  event delivery on Windows) is mocked in tests; the operator's original real-machine symptom
  cannot be re-run in a headless verify.
- The `bb9c83f` plugin-behaviour claim (no `leave-full-screen` when restoring a maximized
  window) is unverified here and untested (finding 1).
- No UX run and no screenshots for this round (finding 7).
