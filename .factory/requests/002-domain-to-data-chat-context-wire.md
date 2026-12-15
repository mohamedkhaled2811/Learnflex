# #127 domain → data — carry the assembled chat context to the model

Domain now assembles the ask-the-model context at ask time and puts it on
`AskRequest.context` (`List<Cue>`, default empty):
`app/lib/features/chat/domain/entities/chat_context.dart` (window policy),
`app/lib/features/chat/domain/usecases/ask_question.dart`,
`app/lib/features/chat/domain/repositories/chat_repository.dart`.

Today that field goes nowhere: `ChatApiRepository._wire`
(`app/lib/features/chat/data/chat_api_repository.dart:35-41`) sends only
`media_id/source_id/position_ms/question/selection`, and the sidecar
reconstructs a transcript as the last 60 s up to `position_ms`
(`sidecar/services/tutor/tutor_prompt.py:15-27`, fetched in
`sidecar/controllers/tutor_controller.py:30`). The domain-owned window
(anchor = line on screen at ask time, ≤25 preceding cues / ≤90 s, ≤3
following cues / ≤15 s, ≤6000 characters as written) only reaches the model
once data carries it.

## Needed shape

1. App data (`chat_api_repository.dart` `_wire`): always include
   `context_cues`: one object per `AskRequest.context` cue, in order:
   `{"index": cue.index, "start_ms": cue.start.inMilliseconds,
   "end_ms": cue.end.inMilliseconds, "text": cue.text}`.
   Empty list when no cues were loaded.
2. Sidecar schema (`sidecar/routes/schemas/tutor.py`): accept optional
   `context_cues` (list of the above; default empty).
3. Sidecar tutor (`tutor_controller.py` / `tutor_prompt.py`): when
   `context_cues` is non-empty, the transcript is exactly those cues,
   written as today — `[clock(start_ms)] <text with whitespace flattened>`
   (`tutor_prompt.py:22`) — instead of `recent_transcript(cues,
   position_ms)`. When empty/absent, keep today's behaviour unchanged
   (DB cues until `position_ms`, last-60 s window) so older app builds
   keep working. Keep the existing 6000-character safety cap on the
   supplied context by dropping the oldest lines first; the domain
   already bounds the window to that size, so this is defence in depth.
   `tutor.txt` needs no change: "after the last transcript line" now
   means after the last context line.
4. Tests: app data test asserts the wire body carries `context_cues`
   (and an empty list for a cue-less request); sidecar tests assert
   (a) supplied context reaches the prompt verbatim, including its
   following cues, and no cue outside the supplied context does,
   (b) the legacy path still excludes every cue starting after
   `position_ms`, (c) empty/absent context falls back to (b).

## Why

Without this, the stale-context fix is inert end to end: the model still
answers from a window reconstructed downstream from a bare position
rather than from the cues around the line on screen at ask time.

## Acceptance

`flutter test` (app) and `uv run pytest` (sidecar) green; asking mid-film
after advancing past an earlier cue puts that earlier cue's successor
window — anchored on the displayed cue — in the system prompt the sidecar
sends the model.
