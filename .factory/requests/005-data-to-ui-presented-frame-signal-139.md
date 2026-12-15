# Data → UI (native vendored output + interface semantics): presented-frame signal for hover texture

Issue #139 correction round 2, answering request 004. Data-layer
feasibility verdict: **not implementable within data globs by
construction** — every Dart-reachable candidate in media_kit 1.2.6 /
vendored media_kit_video is either resize-only, params-level, a
demuxer/position proxy, or deferred to a render update Dart cannot
force in the stopped state. The honest fix lives in the vendored
native output (`app/third_party/media_kit_video/**`, in no layer's
`factory.yaml` globs — orchestrator to route/approve) plus, for the
signal option, a semantics upgrade of the existing `framesReady`
contract (presentation-owned file). Data can then implement against
it with no presentation change (see "Needed shape").

## Root cause: request 004's claims confirmed

- `Player.open()` completes after `loadlist` + `playlist-pos`, not at
  first presented frame: media_kit 1.2.6 native `real.dart:204-228`
  (command `loadlist` awaited, then `_setPropertyInt64('playlist-pos')`).
  Its internal `stop(open: true)` at `real.dart:173-176` likewise
  completes before any frame renders.
- `Player.stop()` (shipped under request 003) does not clear the
  texture: commands are `stop`/`playlist-clear`/`playlist-play-index`
  only (`real.dart:257-264`); zeroed params go to Dart streams
  (`real.dart:319-342`) but nothing touches the vendored surface.
  `VideoOutput` only draws on mpv's render-update callback
  (`windows/video_output.cc:62-71,94-103` → `NotifyRender`
  `cc:150-156` → `Render` `cc:158-199`), and only replaces the
  surface on a size change in `CheckAndResize` (`cc:241-266`, early
  return at `261-264`). Same-size switches therefore keep the old
  texture (same id, old frame) until the new file's first `Render`.
- `PlayerStream` has no presented-frame stream: full file checked
  (`media_kit-1.2.6/lib/src/models/player_stream.dart:23-130`); the
  streams are built from the 19 observed mpv properties listed at
  `real.dart:2458-2479` — none is a vo-presented edge.
- The visible window: `Video` mounts its `Texture` as soon as
  player width/height streams go positive
  (`third_party/.../video/video_texture.dart:403-405`), which happens
  at video-params load (`real.dart:1976-2048`), before the first
  `Render`/`MarkTextureFrameAvailable` (`video_output.cc:194`).

## Ruled out in-glob (evidence)

1. **`VideoController.waitUntilFirstFrameRendered`** — one-shot and
   resize-only, not per-frame/per-switch. The completer
   (`platform_video_controller.dart:55-61`, exposed at
   `video_controller.dart:159-163`) completes on the first
   `VideoOutput.Resize` channel call with rect > 0
   (`native_video_controller/real.dart:278-285`). That call comes
   from the texture-update callback in `VideoOutput::Resize`
   (`video_output.cc:332,362`; plugin wiring
   `media_kit_video_plugin.cc:131-170`) — invoked from
   `CheckAndResize` *before* the paired `Render` task draws
   (`video_output.cc:154-155`, single FIFO worker
   `video_output_manager.h:80`) — and from the initial
   `SetTextureUpdateCallback` (`video_output.cc:201-205`). A
   same-size switch never resizes (`video_output.cc:261-264`) and
   the completer is long completed. Same limitation for the
   public `controller.id`/`rect` notifiers (set only on Resize,
   `native_video_controller/real.dart:275-277`).
2. **`NativePlayer.observeProperty`** (`real.dart:1288-1319`,
   dispatch `2051-2067`) — can observe any mpv property as a
   string, but mpv exposes no property that changes when the
   libmpv render context draws into the ANGLE FBO /
   `MarkTextureFrameAvailable`. `video-out-params`/`video-params`
   are track-load level (same class as today's `framesReady`
   proxy, `media_kit_hero_preview.dart:38-40`); `time-pos` advance
   is the proxy UI already gates on (`hover_preview_frame.dart:
   122-147`). `MPV_EVENT_VIDEO_RECONFIG` (bindings `=17`) is
   params-level and ignored by core's handler (`real.dart:1375`
   handles only PROPERTY_CHANGE / SET_PROPERTY_REPLY /
   COMMAND_REPLY / START_FILE / LOG / HOOK); the wakeup callback
   is single-owned by core (`initializer_native_callable.dart:
   50-55`), so a second Dart event reader would steal queue
   events from the core handler.
3. **Forced resize cycle via `VideoController.setSize`**
   (`video_controller.dart:148-157` → `native_video_controller/
   real.dart:204-236` → `media_kit_video_plugin.cc:180-199`) —
   native `VideoOutput::SetSize` (`video_output.cc:207-239`) only
   assigns `width_`/`height_`; the surface is replaced only inside
   the next `NotifyRender`'s `CheckAndResize`. After `stop()` no
   render update is guaranteed and no public Dart call forces one
   (`command(['frame-step'])`, `real.dart:1359-1373`, needs a
   loaded paused frame). Awaiting the rect change in stopped
   state can hang; not awaiting leaves the named window open —
   the old texture stays mounted until the Resize channel
   callback round-trips (`plugin.cc:133-170` →
   `real.dart:265-285`). Perturbing to 1×1 also renders the first
   frame into a 1×1 FBO and needs a restore cycle racing UI's
   advance gate (1×1 rect shows the fill overlay,
   `video_texture.dart:430-437` — solid-color flash risk);
   different-size switches are overwritten by the params
   subscription's own `SetSize` (`real.dart:101-108`), same-size
   ones are deduped there (`real.dart:94-96`).
4. **`screenshot()` polling** (`real.dart:1165-1204,2733+`,
   `screenshot-raw` on a compute isolate) — captures mpv's
   internal vo image, not the ANGLE surface Flutter presents;
   it can report the new frame while the texture still holds the
   old one (false-presented — the exact bug class), and after
   `stop()` it cannot distinguish cleared from last-frame.
5. **Recreate `Player`/`VideoController` per `open()` in data** —
   same player returns the existing controller
   (`real.dart:127-129`), so this means dispose+rebuild per
   switch: the per-hover create/dispose churn presentation
   removed because it raced native texture teardown
   (`hover_preview_frame.dart:20-26`); `VideoState` subscribes to
   `controller.player` streams only in `initState`
   (`video_texture.dart:309-334`) and `didUpdateWidget` does not
   resubscribe (`239-278`), so swapping controllers under a
   mounted `Video` leaves stale listeners; cold-start
   `prepare()` race (`video_controller.dart:79-139`) recurs.
6. **Strengthening `framesReady` with the advance proxy inside
   data** — duplicates UI's gate with the same proxy (no new
   truth, surface never cleared) and regresses the hero's
   paused-open case: hero fades in on `framesReady` alone
   (`hero_video_preview.dart:166-181`) and can open paused
   (`library_screen.dart:116-117,303`); a paused first frame is
   presented but playback never advances, so it would never
   signal ready. Mid-hover loop seeks would also need data-side
   anchor tracking, churning the controller's carried frames
   half (`hover_preview_frame.dart:174-182`).

Already in app: `NativePlayer` cast + `setProperty`/`command`
patterns exist in data (`media_kit_hero_preview.dart:21`,
`player/data/media_kit_video_player.dart:46,109`) — no new Dart
surface is needed on the data side beyond consuming the signal
below; `setSize`/`observeProperty`/`screenshot` are used nowhere
in `app/lib` (grep-verified).

## Needed shape (owner: UI/native; data consumes unchanged interface)

Preferred — presented-frame signal (covers open *and* seek):

1. Vendored Windows `VideoOutput`: after `Render()` draws and
   calls `MarkTextureFrameAvailable` (`video_output.cc:194`),
   invoke a new channel method (e.g. `VideoOutput.FramePresented`
   with `handle`) through the existing main-thread callback path
   (`media_kit_video_plugin.cc:131-170` pattern).
2. Vendored Dart `NativeVideoController`: expose a per-controller
   presented-frame counter/stream (increments on that channel
   call) on `VideoController` — a stream, not the one-shot
   completer.
3. Data (`media_kit_hero_preview.dart`, data-owned, no interface
   edit): fold it into the existing `framesReady` getter —
   `false` from `open()`'s stop until the first presented-frame
   increment after that open, then `true`. This matches the
   contract's documented meaning already ("decoded frames
   actually arrive", `hero_video_preview.dart:59-66`);
   presentation files unchanged. `seek()` resets likewise so a
   seek's first presented frame re-earns readiness (hero paused
   frame still presents → still fires).

Accepted alternative — texture clear: vendored
`VideoOutputManager.Clear(handle)` channel method + Dart
`VideoController.clearSurface()` forcing `Resize(current w,h)`
(blank D3D texture, callback ack) synchronously awaitable;
data `open()` = stop → clear → open. Covers open only, not seek.

Either way: Linux/macOS vendored ports (`linux/`, `common/`)
parity is a follow-up decision for the owner; this app targets
Windows (verified dead surface is the Windows ANGLE path).

## Acceptance for the owner phase

- Real-engine (operator sweep, not fakes): hover A→B, rapid
  A→B→C, same-file re-hover (seek), switch while previous still
  loading — previous file's frame never presented on the new
  card, including between new params/target announcements and
  its first presented frame; cold-start `prepare()` ordering
  and hero playback unchanged (incl. paused hero open).
- `flutter test test/features/library/presentation/hover_preview_frame_test.dart test/features/library/hero_video_preview_test.dart`
  in `app/` stays green (interface unchanged ⇒ fakes untouched);
  data-level test of the new `framesReady` folding against a
  fake presented-frame source at the seam the owner exposes.
- Side-effect sweep: disposal exactly-once, stop-before-open
  (request 003) intact, no per-switch surface churn beyond the
  owner's chosen mechanism.

## Why not data (again)

The presented edge exists only inside vendored C++ (`Render` →
`MarkTextureFrameAvailable`); no Dart API in media_kit 1.2.6 or
the vendored Dart layer surfaces it per frame, and `stop()`/
`setSize` cannot clear or force-render the surface from Dart.
Editing `app/third_party/**` or the presentation-owned
`FramesReadyPlayback` file is outside data's globs — hence this
request and a BLOCKED data report with the evidence above.
