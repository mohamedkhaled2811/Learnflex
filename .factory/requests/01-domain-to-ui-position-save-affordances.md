# Request 01 — domain → ui: resume prompt affordances + timeline seeks (issue #128, phase 2)

## Why

Phase 1 (domain) froze these position-save rules:

- Watching or seeking answers a standing resume offer by moving on from it;
  the offered spot is no longer a gate on saving.
- `answerResume(false)` (Start over) now clears the saved spot in the
  sidecar at once (position 0, unfinished).
- A new cubit method, `dismissResumeOffer()`, puts the offer away without
  saving anything: the offered spot stands until watching/seeking gives
  playback a spot of its own.
- A new cubit method, `seekTo(Duration)`, seeks and saves the landed spot,
  playing or paused.

## Needed from the UI phase

1. **ResumePrompt** (`app/lib/features/player/presentation/widgets/resume_prompt.dart`):
   today the close (X) icon is labelled `startOver` and wired to
   `onAnswer(false)`, conflating dismiss with start-over. Split them:
   - X → `PlaybackCubit.dismissResumeOffer()` (keep the saved spot);
   - a visible "Start over" text button → `answerResume(false)` (clears the
     saved spot at once).
   Wire through `player_screen.dart`'s existing `onAnswer` callback shape or
   extend it; the cubit methods above are the frozen domain contract.
2. **Timeline seeks** (`timeline.dart`, direct `widget.player.seek` calls):
   route through `PlaybackCubit.seekTo` so a seek while paused saves the
   landed spot and counts as watching started. Direct engine seeks bypass
   the save-on-seek rule (leave/pause saves still capture the position, but
   a paused seek before ever playing would not).
3. **Replay cue** button in `player_screen.dart` (`replayCue`): seek via
   `PlaybackCubit.seekTo` for the same reason; playing afterwards may stay
   on the engine port.

## Acceptance

- X on the resume prompt: prompt gone, saved position unchanged in the
  sidecar (verified at the cubit seam; no new save call).
- Start over on the resume prompt: saved position cleared (0, unfinished)
  immediately, before any playback.
- Timeline seek while paused: saved position becomes the seek target.
- UX scenario `resume-seek-pause` still passes.

## Not needed from data

No sidecar/endpoint change: `PUT /media/{id}/position` with
`{position_ms, finished}` already expresses every frozen write (progress,
resumed spot, cleared 0, finished). Library hero/card/in-progress surfaces
already read the same `last_position_ms` via `GET /library`.
