# Issue #128 summary — Last-played position rules revised

## Root cause
Ordinary card open (resume:null) set a resume offer; `startWatching()` never cleared it and `positionToSave(resumeOffered:true)` returned null — so open → watch → leave saved nothing all visit. Only explicit Resume/X cleared the gate. Timeline/replay seeks also bypassed saving entirely.

## The rules (as implemented)
- Open: resume:null → offer; resume:true → seek to spot; resume:false → clear at once. Opening another file first saves previous file's actual position under its own id.
- Play: marks watching-started, answers any standing offer (no seek to offered spot), writes nothing itself.
- Pause: saves actual position. Seek (seekBy/seekTo/replay, incl. while paused): answers offer, saves landed spot.
- Close/leave: saves actual iff watching started; if never started, writes nothing (offered spot retained, never clobbered with engine 0).
- Resume chosen: seeks to + saves offered spot. Start over: clears immediately (0, unfinished). X dismiss: writes nothing, spot retained.
- Finished: <10s remaining → 0 + finished (unchanged rule; boundary pinned by test).

## What shipped
- Domain: SavePosition by SaveReason {watching,resumed,cleared} replacing resumeOffered; watching-started gating; session-currency guard so stale engine snapshots from a previous file can't arm saves for the next; dismissResumeOffer/seekTo contracts. (Squashed to one green commit 58faf3d after verify caught a red intermediate.)
- Ui: ResumePrompt split into Resume / visible Start-over button / X dismiss (new dismissResumeOffer ARB key EN+AR); timeline seeks (drag-end, semantics step, marker tap) and replay routed through PlaybackCubit.seekTo via onSeek callback threaded Timeline ← ControlBar ← player_screen.

## Verification
Domain verify PASS (719) after correction round; ui verify PASS (725). Behavior tests at real-cubit seams incl. previously broken open+watch+leave, X-then-leave retention, start-over immediate clear, per-site seek saves.

## Residuals
- LOW (accepted): tapping Start watching during engine registration can lose watching-started for that visit (safe direction: spot retained, progress that visit unsaved). Complete fix is cubit-side (guard offer resurrection on watching-started) — domain follow-up candidate.
- replayLine save may read pre-seek position immediately after unawaited seek; later tick/pause/leave saves correct it.
- Cleared film can still show `watched` in sidecar status precedence until next progress save >0 (pre-existing).
