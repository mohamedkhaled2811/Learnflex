# Issue #127 summary — Chat context anchored at displayed cue

## Root cause
Domain never assembled subtitle context at ask time: the model got a bare position plus a stale AskAbout selection snapshot (stored in FeedState.about, cleared on ask/clear/file-open, never on cue advance/seek). The displayed cue lived only in the subtitle overlay.

## What shipped (3 phases, each verified)
- Domain: `ChatContext.at(cues, position)` assembles context fresh per ask — anchor = lastStarted line (always present), preceding ≤25 cues/≤90s, following ≤3 cues/≤15s (operator-ratified bounded departure from the sidecar spoiler-safe rule), ≤29 cues/≤6000 chars dropping farthest-from-anchor first. `AskRequest.context` carries it (default [] = legacy).
- Data: Dart `_wire` sends `context_cues[]` (omitted when empty — legacy byte-identical); sidecar uses supplied cues as transcript (skips DB window), empty/absent keeps legacy last-60s spoiler-safe path exactly; defensive caps 29/6000; tutor.txt header neutralized to `Transcript:`; spoiler tests rescoped to legacy path.
- Ui: player_screen ask site forwards `cues: sub.state.cues` (+1 line, same moment as offset-adjusted position).

## Commits
37513bb domain context · 9f7cbc7 requests · 97d7ef8 ui pass cues · ba3bf6e sidecar tutor context · 394f4a0 chat-data wire (plan 7685ea0, ratification note 93b7d26)

## Verification
Domain verify PASS (709). Data+ui verify PASS: analyze clean, flutter full 710, tutor pytest scoped 786 passed. Full sidecar suite: 914 passed, 17 failed — identical set at base (deck_builder/vocabulary/word_picker), pre-existing rot filed as own issue, zero new failures from this change.

## Residuals (accepted / follow-ups)
- Speaker: Cue entity/DTO carry no speaker, so model infers speaker from text; sidecar renders `Speaker:` when supplied. Adding speaker end-to-end is a separate follow-up.
- Stale-selection path unchanged by design (explicit user pick, chip-visible): if playback advances after picking, selection line can still cite the old line alongside correct context.
- Subtitle-loading window: during load, context covers read-so-far cues.
- Following cues (≤3/≤15s) are operator-ratified; one-constant flip in ChatContext to disable.
