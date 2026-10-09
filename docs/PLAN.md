`# Build plan

Tasks taken from the build phases in [SPEC.md](SPEC.md), in build order. A task is one reviewable change: one branch, one PR.
Finish each phase end to end before starting the next. UI follows [DECISIONS.md](DECISIONS.md) (Cinema Glass).

Columns: **ID** · **Task** · **Done when** · **Needs** (tasks that must be finished first).
Sizes: S ≈ ½ day, M ≈ 1–2 days, L ≈ 3+ days.

## Phase 0 · Skeleton

| ID | Task | Size | Done when | Needs |
| --- | --- | --- | --- | --- |
| P0-1 | Repo layout: `app/`, `sidecar/`, `shared/schemas/`, `docs/`, README with dev setup | S | Folders exist; README says how to run both parts | – |
| P0-2 | Flutter desktop app with media_kit; opens a file and plays it in a bare window | M | Plays one MP4 on Linux (Windows and macOS builds run) | P0-1 |
| P0-3 | FastAPI sidecar: `/health`, token check, 127.0.0.1 only; pytest set up | S | `pytest` green; a request without the token gets 401 | P0-1 |
| P0-4 | App starts and stops the sidecar (free port, random token, waits for `/health`) | M | Closing the app leaves no sidecar process running | P0-2, P0-3 |
| P0-5 | SQLite schema from SPEC › Data model, plus a migration runner | M | A new database is created on first start; migrations run in order | P0-3 |
| P0-6 | SSE progress events from sidecar to app (with a dummy job) | S | The app shows live progress from a 10 s fake job | P0-4 |
| P0-7 | Theme tokens and glass widgets in Flutter (panel, pill tabs, control bar) | M | A static Cinema Glass screen over a playing video | P0-2 |

## Phase 1 · Player and ask anytime

| ID | Task | Size | Done when | Needs |
| --- | --- | --- | --- | --- |
| P1-1 | Player controls: play/pause, seek, speed with pitch correction, volume, fullscreen, frame step, A-B loop | M | All controls work from the glass control bar | P0-7 |
| P1-2 | Keyboard shortcuts (SPEC › Keyboard shortcuts table) | S | Every key in the table works and none clash with text input | P1-1 |
| P1-3 | Audio and subtitle track lists with language tags; switching tracks | S | Test file with 2 audio tracks switches correctly | P1-1 |
| P1-4 | Resume position per file using `media_id` (SHA-256 of size plus first and last 4 MB) | S | Reopening a file offers to resume; renaming the file keeps the position | P0-5, P1-1 |
| P1-5 | Playback error screen showing ffprobe stream details | S | A corrupt file shows its container and codecs, not a crash | P0-4 |
| P1-6 | Subtitle parsing: pysubs2, encoding detection, tag stripping, cue normalization | M | Unit tests pass for SRT, VTT, ASS and SUB, including an SRT in Windows-1256 | P0-3 |
| P1-7 | Subtitle sources: external file next to the video, embedded track extracted with ffmpeg, PGS flagged as image-based | M | Spec matrix rows for ASS, VTT and PGS behave as required | P1-6 |
| P1-8 | Subtitle overlay: clickable word spans, native-language line, blur mode, ±100 ms sync offset | M | Clicking a word gives its text and cue index; `[` and `]` shift timing | P1-7, P0-7 |
| P1-9 | LLM client: OpenAI-compatible API, structured-output fallback chain, jsonschema validation with 2 retries, backoff | M | Tests against a mock server cover all three JSON modes and the retries | P0-3 |
| P1-10 | Settings screen for the provider: presets, key stored in the OS keychain, Test connection, remote-provider notice | M | Works with Ollama and one remote API; the notice shows for remote providers | P1-9 |
| P1-11 | Single card on demand (`POST /cards/single`) shown in the panel | S | Clicking an unknown word shows a card within a few seconds | P1-8, P1-9 |
| P1-12 | Chat context builder with spoiler rule | S | The unit test fails if any cue after the current position gets in | P1-6 |
| P1-13 | Chat: SSE streaming into the Feed, pauses playback, `A` focuses the box, "Ask about this" on selected words | M | Answers stream in Arabic; follow-up questions keep context | P1-11, P1-12 |
| P1-14 | Playback test matrix: collect sample files in `test-media/` and check each in a release build | M | All 8 rows pass on Linux; Windows and macOS checked | P1-1 … P1-8 |

## Phase 2 · Pre-watch analysis

| ID | Task | Size | Done when | Needs |
| --- | --- | --- | --- | --- |
| P2-1 | Tokenizing with spaCy and the candidate filter (stop words, named entities, wordfreq levels, known words, cap of 150) | M | Unit tests for each filter rule | P1-6 |
| P2-2 | Expression pass: 40-cue windows overlapping by 5, substring check | M | Invented expressions are rejected in tests | P1-9, P2-1 |
| P2-3 | Card pass: batches of 15 to 25, `keep:false` dropped, retries, context budget | M | A full movie produces cards; failed items are logged and skipped | P2-2 |
| P2-4 | Analysis job: cache key, save per batch, resume after a crash, progress events | M | Killing the sidecar mid-run and restarting continues from the last batch | P2-3, P0-6 |
| P2-5 | Pre-watch screen: progress, quiz (K/D keys), Skip, Start watching, comprehension estimate | M | Quiz answers set word status; the estimate updates live | P2-4 |
| P2-6 | Timeline markers: word and expression styles, merge within 8 px with a count, hover list, click seeks 2 s before | M | Markers appear as cards are saved and vanish when a word is known | P2-4, P1-1 |
| P2-7 | Feed posts cards when playback reaches them, "seen again" chips, auto-scroll, pause on unknown words | M | Watching through a scene posts each card once | P2-6, P1-13 |
| P2-8 | Speech-recognition subtitles with faster-whisper: model size setting, progress, cancel, cache | L | The MP4 with no subtitles gets working subtitles with word timings | P1-7, P0-6 |

## Phase 3 · Vocabulary and review

| ID | Task | Size | Done when | Needs |
| --- | --- | --- | --- | --- |
| P3-1 | Profiles: picker, native and target language, level; data kept per profile | M | Two profiles never share known words | P0-5 |
| P3-2 | Known-words bootstrap ("mark the N most common words") and import from a list or CSV | S | A C1 profile skips easy words in its first film | P3-1, P2-1 |
| P3-3 | Vocabulary screen: search, filters, sorting, notes, mark known, delete | M | Saved words survive deleting the cache | P3-1 |
| P3-4 | Play clip (2 s before to 1 s after the cue); shows text only if the file is missing | S | Moving the file falls back to text without an error | P3-3 |
| P3-5 | Export to CSV and Anki TSV | S | The TSV imports into Anki with the term in bold | P3-3 |
| P3-6 | Review with FSRS: Again, Hard, Good, Easy, plays the clip | M | Due cards are scheduled the way the `fsrs` package says | P3-4 |

## How to work a task

1. Branch `p1-6-subtitle-parsing` from `main`.
2. Build it, add the tests the spec asks for, run them.
3. Write any choice the spec leaves open in `DECISIONS.md`.
4. Tick the matching box in SPEC › Build phases once the whole phase is done.
