# Issue #128 summary — Last-played position rules revised

## Root cause
Ordinary card open (resume:null) set a resume offer; `startWatching()` never cleared it and `positionToSave(resumeOffered:true)` returned null — so open → watch → leave saved nothing all visit. Only explicit Resume/X cleared the gate. Timeline/replay seeks also bypassed saving entirely.

## The rules (as implemented)
- Open: resume:null → offer; resume:true → seek to spot; resume:false → clear at once. Opening another file first saves previous file's actual position under its own id.
- Play: marks watching-started. (Round 2 changed this: a standing offer is now implicitly resumed — seek to + save the offered spot. See correction round 2 below.)
- Pause: saves actual position. Seek (seekBy/seekTo/replay, incl. while paused): answers offer, saves landed spot.
- Close/leave: saves actual iff watching started; if never started, writes nothing (offered spot retained, never clobbered with engine 0).
- Resume chosen: seeks to + saves offered spot. Start over: clears immediately (0, unfinished). X dismiss: writes nothing, spot retained.
- Finished: <10s remaining → 0 + finished (unchanged rule; boundary pinned by test).

## What shipped
- Domain: SavePosition by SaveReason {watching,resumed,cleared} replacing resumeOffered; watching-started gating; session-currency guard so stale engine snapshots from a previous file can't arm saves for the next; dismissResumeOffer/seekTo contracts. (Squashed to one green commit 58faf3d after verify caught a red intermediate.)
- Ui: ResumePrompt split into Resume / visible Start-over button / X dismiss (new dismissResumeOffer ARB key EN+AR); timeline seeks (drag-end, semantics step, marker tap) and replay routed through PlaybackCubit.seekTo via onSeek callback threaded Timeline ← ControlBar ← player_screen.

## Verification
Domain verify PASS (719) after correction round; ui verify PASS (725). Behavior tests at real-cubit seams incl. previously broken open+watch+leave, X-then-leave retention, start-over immediate clear, per-site seek saves.

## Correction round 2 (operator, PR #133 review) — supersedes the Play/Start-watching rows above
Symptom: pressing Start watching or Skip quiz (prominent, central prewatch buttons) removed the resume message, so resuming required clicking Resume first, then Start — and the prominent path silently forfeited the saved spot (offer + Start + immediate leave saved position 0).

New invariant: **no entry into watching silently drops a standing resume offer.** An offer ends only by Resume / Start watching / Skip quiz / playback-start (all resume it), Start over (clears DB), X (declines; DB held until watching/seeking), or an explicit seek (landed spot replaces it).

- Play (engine playing / Space / control): offer standing → implicit resume (seek to + save offered spot, offer cleared). No offer → arms watching-started, writes nothing. (Round 1 cleared the offer here — changed.)
- Start watching / Skip quiz: offer standing → exactly Resume, then play. No offer → play from engine spot. From-start now requires Start over or X first — both visible in the prompt before Start is pressed; nothing on the button says so (ratification point, flagged on PR).
- Registration race (round-1 LOW, fixed): sidecar answering after watching started → seek to + save offered spot; no offer resurrects over a running film; watching-started made during engine-open is preserved (generation-scoped).
- Everything else unchanged: pause/seek/tick/close saves, Start over clears at once, X writes nothing, finished rule.

Shipped as `fcea9b1` (cubit + state doc + tests only; no UI/surface change needed, no requests filed). Reproduction first: 6 failing tests incl. the position-0 clobber; 11 new adversarial cases after (engine-playing resume, pre-length Start, both registration/open races, seek-replaces pin, dismiss-then-start, Resume-then-Start single seek).

## Verification (round 2)
Verify PASS on `1bb3be5..fcea9b1`: `flutter analyze` clean, `flutter test` 735 passed (725 + 10 net), sidecar pytest N/A (no sidecar files). No UI files touched → UX triage skipped this round.

## Residuals
- LOW (accepted, round 2): a stale engine-playing snapshot published right after resubscribe could preserve watching-started and auto-resume in registration, removing the Start-over/X choice. Direction is resume, never spot-loss; post-subscribe case untested.
- LOW: "skipping the quiz" test duplicates the Start-watching test body (shared cubit seam verified) — maintenance only.
- LOW: branch sits behind `origin/main` (67 commits at verify time) — rebase + re-verify on current base before merge if the operator wants it current.
- Round-1 LOW registration residual: FIXED in round 2 (above).
- replayLine save may read pre-seek position immediately after unawaited seek; later tick/pause/leave saves correct it.
- Cleared film can still show `watched` in sidecar status precedence until next progress save >0 (pre-existing).
