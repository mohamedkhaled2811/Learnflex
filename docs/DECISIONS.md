# Decisions

Choices made where the spec is silent. Newest last.

## 2026-10-08 · UI direction: "Cinema Glass" (design option D)

Picked from four options on the design canvas (https://claude.ai/artifact/XKPeLenfHMqDtSwcNYjoNw).

- Video fills the whole window. The side panel and the controls float over it as frosted-glass panels (blur, about 62% dark fill, 1 px white border at 9%).
- Side panel: about 420 px wide, 26 px corner radius, inset 24 px. A pill switch at the top picks **Feed** (cards and chat in one stream, which is the spec's default), **Cards** or **Chat**. It collapses with `T`.
- Controls: a floating pill-shaped bar at the bottom left of the panel, with the timeline, play, replay, 0.75× replay, blur, subtitles and fullscreen buttons.
- Fullscreen needs no separate drawer layout because the panel already floats.
- The video area keeps the panel's width clear for subtitles, so they are never covered.

**Colors**

| Token | Value | Use |
| --- | --- | --- |
| `bg` | `#050608` | window background behind the video |
| `glass` | `rgba(22,24,32,.62)` + blur 22 | panels, control bar |
| `text` | `#E6E8EF` | body text |
| `muted` | `#A3A8B8` | secondary text, timestamps |
| `accent` | `#5865F2` | active tab, send button, highlighted subtitle word |
| `accentSoft` | `#8C95FF` | word markers, card outline |
| `progress` | `#66C0F4` | played part of the timeline, Arabic translation (`#9FD8FF`) |
| `expression` | `#F0B232` | expression markers and tags |

**Type:** Outfit for the interface, Noto Naskh Arabic for native-language text.

## 2026-10-08 · Sidecar auth and layout

- The token travels as `Authorization: Bearer <token>` and is checked on every route, `/health` included (the app already has the token when it polls). Compared with `secrets.compare_digest`.
- The sidecar is flat modules (`sidecar/main.py`, …) managed with uv, not an installable package. PyInstaller points at `main.py`.
- Python pinned to 3.12 via `.python-version`; `requires-python >= 3.11` as the spec says.

## 2026-10-08 · Migrations

- Numbered SQL files in `sidecar/migrations/` (`001_initial.sql` is the spec's schema verbatim), applied in number order. The current version is `PRAGMA user_version`; each file runs in one transaction with the version bump, so a failed migration leaves the database at the previous version.
- The app passes `--data-dir`; the database is `<data-dir>/learnflex.sqlite`, created and migrated before the server starts.

## 2026-10-08 · Bare player (P0-2)

- File picker is the official `file_selector` package with a "Video files" group and an "All files" group, so unknown extensions still open. A path passed on the command line opens directly (handy for testing).
- Built with Flutter 3.47.6. **Known issue:** on Linux, Flutter renders with Impeller and media_kit logs `EGL display or context is invalid` and falls back to software video output (CPU copy of each frame). Fixed after P1-14, see "GPU video on Linux" below.

## 2026-10-08 · Sidecar lifecycle (P0-4)

- The app picks a free port by binding `127.0.0.1:0`, makes a 32-byte random token, and starts the sidecar with `--port= --token= --data-dir= --watch-stdin` (`=` form because a base64url token can start with `-`). It polls `/health` every 100 ms for up to 30 s.
- **Stopping:** one mechanism for every exit path. The app holds the sidecar's stdin pipe open; with `--watch-stdin` the sidecar exits when it reads EOF. The OS closes the pipe whenever the app exits, including crashes and `kill -9`, so no shutdown hook is needed. Dev caveat: a Flutter hot restart keeps the old sidecar until the app quits.
- Data dir is `path_provider`'s application support folder (`~/.local/share/com.learnflex.learnflex` on Linux).
- In development the app finds `sidecar/main.py` by walking up from its executable and runs it with `sidecar/.venv`'s Python (not `uv run`, so the process the app holds is the sidecar itself). The packaged PyInstaller binary comes with release packaging.

## 2026-10-08 · Progress events (P0-6)

- SSE, not WebSocket: one-way server-to-app is all jobs and chat need. The sidecar sends `StreamingResponse` with `text/event-stream`, one JSON object per `data:` line; the app reads them with `SidecarClient.events(path)` on plain `dart:io` `HttpClient` (no extra package).
- `GET /demo/progress` and the "Run demo job" card were Phase 0 scaffolding; removed in P2-4.

## 2026-10-08 · Cinema Glass widgets (P0-7)

- Fonts are bundled as assets (`app/assets/fonts/`, the variable TTFs from google/fonts with their OFL licenses), not fetched with `google_fonts`, so the app stays offline. Flutter applies `FontWeight` to the variable `wght` axis, so one file per family is enough.
- Tokens live in `app/lib/theme.dart` (`Tokens`), widgets in `app/lib/glass.dart`: `GlassPanel` (BackdropFilter blur 22 + 62% fill + 9% border), `PillTabs`, `CtlButton` (44 px round), `ControlBar` with a painted timeline. Values come from the Glass artboard on the design canvas.
- The screen is static: control buttons have no actions yet (P1-1), the timeline shows a fixed position (P2-6 adds markers), and the panel only switches tabs. The control bar ends 44 px left of the panel, as in the design.

## 2026-10-08 · Player controls (P1-1)

- Speed uses mpv's `speed` property through `Player.setRate`; mpv's `audio-pitch-correction` is on by default, so pitch stays natural. The menu offers 0.5× to 2× in 0.25 steps.
- A-B loop uses mpv's `ab-loop-a` / `ab-loop-b` properties. One button cycles set A → set B → clear, like mpv's `l` key; if B is set before A in time, the two are swapped. Opening a file clears the loop, because mpv keeps it across files.
- Frame step is mpv's `frame-step` command (it also pauses). Only forward stepping has a button.
- Fullscreen is the native window fullscreen from media_kit_video (`defaultEnterNativeFullscreen`), so the whole Cinema Glass layout goes fullscreen with the video. The app tracks the state itself because there is no query for it.
- The timeline seeks on tap and on drag release (not while dragging).

## 2026-10-08 · Keyboard shortcuts (P1-2)

- One `HardwareKeyboard` handler on the player screen, not `Shortcuts`/`Actions`. It sees keys before the focus tree, so a button that was just clicked can't take Space for itself.
- It does nothing while a text field has focus (Escape leaves the field) or while a menu or dialog is open.
- Done now: Space, ← / → (±5 s, repeat while held), A (pause, open the panel, focus the ask box), T (panel), F (fullscreen) and Escape (leave fullscreen). R, S, B, L, `[` and `]` act on subtitle cues, so they come with the overlay in P1-8.
- Hiding the panel with T lets the control bar use the full width; a small chevron button at the top right brings the panel back.

## 2026-10-08 · Audio and subtitle tracks (P1-3)

- One menu behind the subtitles button lists audio tracks and subtitle tracks with language tag, title, codec and channels (mono, stereo, 5.1, 7.1).
- Audio switches in mpv (`setAudioTrack`). The check mark reads mpv's `aid` when the menu opens, because media_kit reports `auto` until a track is set by hand.
- The subtitle choice is app state only: it picks the source for the app's own overlay (extracted by the sidecar in P1-7, drawn in P1-8). media_kit's subtitle view is turned off, so mpv's selected subtitle is never drawn. Image-based tracks (PGS, VobSub) are listed but disabled as "image-based, can't be read".
- Test file: `test-media/two_audio.mkv` = the H.264 sample + a 440 Hz `eng` and an 880 Hz `ara` audio track + an `eng` SRT and an `ara` ASS track, made with ffmpeg's `sine` source.

## 2026-10-08 · Resume position (P1-4)

- `media_id` = SHA-256 over the file size as a decimal string, then the first 4 MB, then the last 4 MB (`sidecar/media.py`). Files under 8 MB are hashed in overlapping pieces, which is still stable.
- `POST /media/open {path}` hashes the file, upserts the `media` row (a renamed or moved file keeps its row; only `path` changes) and returns `media_id`, `title` and `last_position_ms`. `PUT /media/{id}/position {position_ms}` saves it.
- The app saves every 5 s while playing, on every pause, before opening another file and on dispose. A position within 10 s of the end saves as 0, so a finished film starts over.
- If the saved position is over 5 s the app shows "Resume from mm:ss?" with Resume and ×. Saving is held off until it's answered, so an unanswered offer can't overwrite the saved spot. Playback never waits for the sidecar.
- Sidecar routes open a short-lived SQLite connection per request through `db.session()` (commit or roll back, then close).

## 2026-10-08 · Playback error screen (P1-5)

- `POST /media/probe {path}` runs ffprobe (from `PATH` in development) and returns the container name, duration, a short list of streams (type, codec, profile, size, pixel format, channels, language) and ffprobe's own error text. It never raises: a missing ffprobe, a timeout and an unreadable file all come back as `error`.
- The app shows "Can't play this file" on the first error media_kit reports for the open file (mpv log lines at error level from the loader, demuxer and decoders), with the probe result under it. "Keep watching" hides it for the rest of that file, because some errors are a single bad frame, not a dead file.
- A file that only makes mpv warn (for example a truncated MKV) would sit at 0:00 forever. The 5 s position-save timer doubles as a watchdog: playing, not buffering, not finished, and the position hasn't moved since the last tick → the same error screen with "Playback is stuck at mm:ss".
- Test files: `test-media/broken_header.mp4` (first 4 KB zeroed; mpv can't load it, ffprobe reports "moov atom not found") and `test-media/broken_truncated.mkv` (the first 30 KB of `two_audio.mkv`; ffprobe still lists all five streams).

## 2026-10-08 · Subtitle parsing (P1-6)

- `sidecar/subtitles.py`: `parse(bytes, fps=23.976)` → cues `{index, start_ms, end_ms, text, raw_text}`. `fps` only matters for frame-based formats (MicroDVD); P1-7 passes the video's frame rate.
- Encoding: try UTF-8 (BOM or not) first, because charset detection can misread short UTF-8 files; only if that fails, ask charset-normalizer.
- `text` = pysubs2's `plaintext` (ASS tags gone, `\N` → newline), then leftover HTML tags removed, HTML entities unescaped, spaces collapsed, blank lines dropped. `raw_text` = the event text as pysubs2 holds it (SRT/VTT formatting already converted to ASS tags).
- Skipped: ASS `Comment:` lines and vector drawings (`\p1`). Empty cues dropped; sorted by start then end; numbered from 0.
- `for_analysis(text)` removes `[…]` and `(…)` sound descriptions, everything from ♪/♫ to the end of the line, and uppercase speaker labels (`JOHN:`, `- MARY:`). Parentheses are included because SDH subtitles use both. Display uses the full `text`.

## 2026-10-08 · Subtitle sources (P1-7)

- `POST /media/open` also returns `subtitle_sources`: files next to the video whose name is `<video stem>.<anything>.{srt,vtt,ass,ssa,sub}` (the middle part's first piece is the language, so `Movie.en.forced.srt` → `en`), then the embedded subtitle streams from ffprobe. A source is `{kind, locator, lang, codec, title, image}`; `locator` is the file path or the stream index.
- `image` is true for codecs ffmpeg can't turn into text (PGS, VobSub, DVB) and for a `.sub` that has a matching `.idx` (VobSub, not MicroDVD). The menu shows those disabled as "image-based, can't be read"; speech recognition (P2-8) is the fallback.
- `POST /subtitles/load {media_id, kind, locator, codec, lang}` → `{source_id, cues}`. Embedded tracks are extracted with ffmpeg: ASS/SSA stay ASS, every other text codec is converted to SRT, then parsed by `subtitles.parse`. MicroDVD files get the video's frame rate from ffprobe.
- Cues are stored in `subtitle_sources` + `cues`. A repeat load reads them back: embedded sources match on media id + stream index, external files on the SHA-256 of their bytes. An edited external file gets a new source row and the old one is kept, because analyses may point at it.
- Extraction runs inside the request and reads the whole file, which can take several seconds on a large MKV. The app shows "Loading subtitles…" meanwhile. Move it to a job with progress if that becomes annoying.
- App: the default source is an external file in the target language or with no language, then an embedded text track in the target language. The target is English until profiles exist (P3-1). MKV's 3-letter tags are mapped to 2-letter codes for the comparison (`languages.dart`). The menu also has "Load subtitle file…". Cues stay in memory for the overlay (P1-8).
- Known: media_kit clears its track list when a file reaches the end, so the audio section says "No audio tracks" until you seek back.
- Test files: `test-media/vp9_opus.webm` (VP9 + Opus, 10 s) with `vp9_opus.vtt` next to it.

## 2026-10-08 · Subtitle overlay (P1-8)

- `SubtitleOverlay` (`app/lib/overlay.dart`) draws the lines on screen at playback time − offset (`activeAt`, a binary search that also catches overlapping ASS lines). It listens to the position itself and rebuilds only when the set of lines on screen changes.
- Words come from `tokenize` (letters, marks and digits, with `'`, `’` and `-` inside a word, so "can't" and "well-known" stay whole). Each word is its own widget with a hover colour and a click handler; the text between words isn't clickable.
- It sits beside the panel and above the control bar, so it is never covered. The resume prompt moved under the title to stay out of its way.
- Clicking a word pauses and shows the word, its line number and time, and the line in the panel. That card is a placeholder until P1-11 generates real cards. Pausing on click is always on until settings exist.
- Second line: an external file tagged with the native language (untagged files don't count), then an embedded track in it. Native is Arabic until profiles (P3-1). It's drawn in Noto Naskh Arabic, right to left, and can be changed under "Second line (L)" in the tracks menu.
- Keys: R replays the line being heard (or the last one) from its start. S does the same at 0.75× and restores the previous speed when the line ends. B blurs the text until the pointer is over it. L hides or shows the second line. `[` / `]` shift by −/+100 ms (key repeat works), show the new value under the title, and save it per file (`PUT /media/{id}/offset`; `/media/open` returns `subtitle_offset_ms`).

## 2026-10-08 · LLM client (P1-9)

- `sidecar/llm.py`, one async client (`httpx2`, pydantic's maintained httpx successor, already used by the test client) for any OpenAI-compatible `/chat/completions`.
- Structured output: start at `json_schema`; a 400 or 422 reply moves the client down to `json_object`, then plain text (schema in the prompt, first `{…}` taken from the reply, which skips prose and code fences). The client remembers the mode it reached, so the detected mode can be stored per base URL and model (P1-10).
- Every reply is validated with jsonschema. An invalid reply goes back to the model as an assistant turn plus "Your previous output was invalid: <error>. Return only valid JSON.", up to 2 times; then `InvalidOutput`, which callers log and skip.
- 429 and 5xx: retry after 1 s, 2 s and 4 s (so at most 4 requests), then `LLMError`. Other HTTP errors, timeouts and connection failures become `LLMError` at once, with a readable message.
- An empty API key is sent as `Bearer none`, because Ollama ignores it but some proxies need a header.
- Checked against the local Ollama: `llama3.1` answered a schema request in 0.7 s in `json_schema` mode. `qwen3.5:9b` (a thinking model) didn't answer within the 120 s timeout, so model choice matters for analysis speed.

## 2026-10-08 · Provider settings (P1-10)

- The sidecar owns settings and keys. Values are JSON in the `settings` table, with the spec's defaults filled in for anything not saved. `GET /settings` adds `api_key_set` and `remote`; it never returns the key. `PUT /settings` takes any subset, and an `api_key` field goes to the OS keychain (Python `keyring`: Secret Service on Linux, Keychain on macOS, Credential Manager on Windows) under service `learnflex`, one key per base URL, so switching presets keeps each provider's key. `""` deletes it.
- `POST /llm/test {base_url, api_key?, model?}` calls `GET /models`. With a model, it also sends a tiny schema request, which finds the JSON mode that works (P1-9), and stores it as `llm_mode:<base_url>|<model>`. A model missing from an Ollama server (port 11434) returns `ollama pull <model>` as a hint, shown with a Copy button.
- `settings.make_llm(conn, "analysis" | "chat")` builds the client from saved settings, key and stored mode; an empty chat model means the analysis model.
- The dialog (gear button in the top bar) shows presets (they only fill in the base URL and clear the model choice), base URL, API key, and analysis and chat models listed by Test connection. Save stores everything, then checks each chosen model and stays open with the error if one fails.
- Remote notice: whenever the base URL's host isn't this machine, the dialog says subtitle text and questions are sent to that host and video and audio never leave the computer (SPEC rule 8).
- Not in the dialog yet: temperatures, context length, parallel requests and timeouts. They are stored settings with the spec's defaults and can get controls when someone needs them.

## 2026-10-08 · Single cards on demand (P1-11)

- The card-pass prompt is `sidecar/prompts/card_pass.txt` and the schema is `shared/schemas/card_pass.schema.json`, as the spec asks (prompt version 1, `cards.PROMPT_VERSION`). The prompt text is the spec's, word for word ("a English tutor" included).
- `POST /cards/single {source_id, cue_index, term}`: the sidecar reads the line and the lines before and after it from `cues`, sends one item with id `c<cue>-1`, and returns the card whose id matches (502 otherwise). `keep: false` is ignored, because the learner asked. No model chosen gives a 409 that points to Settings.
- Learner until profiles exist (P3-1): target English, native Arabic, level B1 (`cards.DEFAULT_PROFILE`).
- On-demand cards are cached in the app's memory per subtitle source, line and word, not in SQLite. The `cards` table needs an analysis row, and on-demand cards can join it when the analysis job exists (P2-4).
- The card shows term, IPA, type/register/level tags (`word` and `neutral` hidden), the translation, meaning and explanation right to left in Noto Naskh Arabic, the example, the line with its time, and Replay line. Save, "I know this" and "Ask more" come with vocabulary (P3) and chat (P1-13).
- Sidecar errors now reach the UI as FastAPI's `detail` text (`SidecarException`).
- Measured: about 5 s for a card with `llama3.1` on the local Ollama.

## 2026-10-08 · Chat context (P1-12)

- `sidecar/chat.py` builds the messages: the system prompt from `sidecar/prompts/chat.txt` (the spec's text) with languages, level, title and transcript, then the last 6 chat messages for the file, then the question, preceded by `Selected: …` when it came from a selection or a card.
- Transcript: lines whose start is within the last 60 s and not after the position, each prefixed with `[mm:ss]` (`[h:mm:ss]` past an hour), with line breaks inside a cue flattened. Over about 1,500 tokens (characters ÷ 4), the oldest lines go first. With nothing heard yet it says "(nothing said yet)".
- The position is in cue time: the app sends playback position minus the subtitle offset, the same time the overlay uses, so the model's "now" matches what's on screen.
- The spoiler test (`tests/test_chat.py`) checks 773 positions across a 10-minute file and fails if any later line appears; making the builder leak 5 s ahead makes 772 of them fail.

## 2026-10-08 · Chat (P1-13)

- `POST /chat {media_id, source_id, position_ms, question, selection?}` streams SSE `{"delta"}` events, then `{"done": true}` or `{"error"}`. It builds the context with `chat.build_messages` (cues up to the position from the loaded source, the file's title, the last 6 messages), stores the question before asking and the answer once it's complete, both with `media_id` and position. A failed answer isn't stored.
- `LLM.stream()` sends `stream: true` and yields `delta.content`. It doesn't back off on 429/5xx: the error shows in the Feed and the learner asks again.
- Language: the user message sent to the model ends with "(Answer in Arabic.)" (the native language). Without it, `llama3.1` answered English questions in English; a trailing system message instead made it return nothing. The stored question doesn't include it. The system prompt is still the spec's.
- Until profiles exist (P3-1), the one learner is profile row 1, created on first use (`cards.profile_id`).
- App: the panel's Feed is one chronological list of cards and messages; the Cards and Chat tabs filter it. Clicking a word adds its card; the Feed follows new items unless you've scrolled up. Answers stream in, with "…" before the first piece, right to left when they start with an Arabic letter. Asking pauses playback.
- "Ask about this": shift+click picks words in the overlay (highlighted), a chip above the subtitles turns them into the question's subject (`Selected: <words> — in "<line>"`), shown as a removable "About:" chip over the ask box. A card's "Ask more" does the same for its term.
- The ask box keeps focus after Enter, so follow-up questions don't trigger shortcuts.
- The native-language text style is Outfit with Noto Naskh Arabic as the fallback, so Arabic uses Naskh and Latin words inside it stay in Outfit.

## 2026-10-08 · Playback test matrix (P1-14)

- `tools/make_test_media.sh` rebuilds the samples in `test-media/` (gitignored) with ffmpeg, so Windows and macOS can be checked with the same files. Row 1 is 4K HEVC 10-bit with HDR10 tags. PGS can't be produced with ffmpeg (there is no PGS encoder, and text can't become pictures), so row 1 has an ASS track only; image-based flagging is covered by `test_sources.py`.
- Results, Linux release build (Ubuntu 22.04, system libmpv 0.34.1), checked on a virtual X display:

| Row | File | Result |
| --- | --- | --- |
| 1 | MKV, HEVC 10-bit HDR 4K, DTS ×2, ASS | Plays; switching to the second DTS track works; ASS parsed with tags stripped. PGS: not testable here |
| 2 | MP4, H.264, AAC, no subtitles | Plays. Offering speech recognition comes with P2-8 |
| 3 | AVI, Xvid, MP3 | Plays |
| 4 | WebM, VP9, Opus, external `.vtt` | Plays; VTT picked and loaded |
| 5 | MKV, AV1, Opus | Plays |
| 6 | MPEG-TS, MPEG-2, AC-3 | Plays |
| 7 | MOV, HEVC, rotation tag | Plays upright, matching mpv's own rotation (after the fix below) |
| 8 | SRT in Windows-1256 | Arabic decoded and shown in the right word order (after the fix below) |

- Fix: rotated video crashed the app. libmpv 0.34's CPU output path (used when media_kit can't share a GL context, see P0-2) asserts in `mp_image_crop` on rotated frames. mpv now runs with `video-rotate=no`, and the app turns the `Video` widget with a `RotatedBox`, by the clockwise angle `/media/open` returns (`rotate`, read from ffprobe: the `rotate` tag on ffprobe 4, otherwise the negated display-matrix rotation).
- Fix: the overlay lays out each line in its own direction, so a right-to-left subtitle line no longer comes out in reverse word order.
- Impeller is turned off in the Linux runner (`fl_dart_project_set_enable_impeller(project, FALSE)`), so Flutter uses Skia, which media_kit's GL texture sharing is built for. On the virtual display EGL still isn't available (no GPU there), so whether the GPU path now works on a real Linux desktop, and whether 4K HDR plays smoothly, still has to be checked by eye on real hardware.
- Not checked here: Windows and macOS builds, and smoothness on real hardware.

## Failure vocabulary and error mapping

- `ServerFailure` vs `NetworkFailure` is split by **"did the sidecar answer?"**, not by status class. Every non-2xx reply is a `ServerFailure` and keeps its code in `ServerFailure.status`, including 401 and 5xx; only a socket, DNS or timeout problem is a `NetworkFailure`. A 401 is an authentication failure to fix, a 500 is a bug to report, and neither is "the machine is offline" — lumping them into one network bucket is what made a 401 and a 500 indistinguishable at the UI.
- `StartupFailure` covers everything that stops the sidecar from ever answering: it exited during startup, `/health` never returned, `sidecar/main.py` is missing, or `Process.start` itself failed. `ValidationFailure` is a payload that is not the JSON the app expects. `CacheFailure` and `CancelledFailure` have no producer yet; they are in the sealed set for the repository and job issues to use.
- `toFailure` maps only errors with a reliable general classification; an unmapped error returns `null` so the caller can report it with its stack trace instead of disguising it as a network problem.
- `toFailure` is idempotent: an input that is already a `Failure` passes through unchanged, so a boundary can map defensively without collapsing a `ServerFailure` into a `NetworkFailure`.
- Equatable for value equality, with `ServerFailure` overriding `props` to include `status` — otherwise two failures with the same message but different status codes compare equal.
- The contract's `Failure` snippet does not compile as written: `const ServerFailure({required this.status, required super.message})` cannot bind a named super parameter to a positional super constructor. All six constructors take a **named** `{required message}` for consistency instead.

## Sidecar launcher and client

- `SidecarLauncher` owns the process, port and token for the app lifetime. The app shares one `SidecarClient` built from that launcher; the client owns one reusable `dart:io` `HttpClient` with a 5-second connection timeout. The app-level lifecycle owner closes the client before stopping the launcher. The launcher still closes the process stdin so `--watch-stdin` can shut the sidecar down on EOF. UI screens and dependency-reset code do not own or close the shared client.
- Non-streaming `send` has no global request deadline. A blanket 30-second limit would cut off valid sidecar operations whose own budgets are longer: the LLM test allows 60 seconds, LLM analysis/card requests allow up to 120 seconds, and subtitle extraction allows up to 600 seconds. Keep the 5-second connection timeout; long operations use their own deadlines or job/event APIs. The request-scoped timeout cleanup remains available when a specific operation has an explicit deadline.
- Startup health polling has one 30-second total budget covering connection attempts, each health response and its body, and retry delays. Each `/health` attempt receives only the remaining startup time.
- SSE `events` has no idle/read timeout because a quiet stream is valid. Cancelling its subscription stops and discards that response connection while keeping the shared client available for other calls. Closing the entire client is reserved for app shutdown.

## GPU video on Linux

- Cause of the ~20 fps playback on a real X11 desktop (NVIDIA): Flutter 3.47 keeps its EGL context current only on the raster thread, but media_kit_video 2.0.1 creates its video output on the platform thread and reads `eglGetCurrentContext()` there. It finds nothing, logs `EGL display or context is invalid` and copies every frame through the CPU. Upstream main (checked 2026-10-08) has the same check.
- `media_kit_video` is vendored in `app/third_party/media_kit_video` (pinned by `dependency_overrides`). The patch in `linux/video_output.cc`: when no context is current on X11, get the display with `eglGetDisplay` on GDK's X display (the same `EGLDisplay` Flutter uses) and pick an RGBA8 GLES2 config for mpv's own context. Frames still reach Flutter through the existing EGLImage hand-off. Wayland is unchanged.
- Once the window has drawn, GTK leaves its GLX context current on the platform thread, and NVIDIA then refuses to make an EGL context current there (`EGL_BAD_ACCESS`, 0x3002). Opening a file from the app (not from the command line) hit this. The patch releases GDK's context around mpv's EGL work in setup and teardown and restores it afterwards. Teardown on the platform thread skips deleting Flutter's texture name (it lives in the raster thread's context), a small leak per closed video.
- Checked on an RTX 4060 Ti under X11: the log says `H/W rendering with isolated EGL context` and the 4K HEVC 10-bit row plays with the GPU's decoder in use, both from the command line and when opened 4 s after the window is up.
- Drop the vendored copy when a media_kit_video release handles this.

## 2026-10-08 · Candidate filter (P2-1)

- `sidecar/candidates.py`: `tokenize(cues, lang)` runs spaCy over each cue and `select(tokens, lang, level, known)` returns the candidates in time order: `{lemma, term, zipf, cue, occurrences}`, each occurrence with character offsets into the cue's `text`.
- Sound descriptions, songs and speaker labels are blanked with spaces before tokenizing (`subtitles.blank_non_dialogue`), not removed, so offsets still point into the displayed text.
- spaCy model: `<lang>_core_web_sm`, then `<lang>_core_news_sm`, loaded without the parser. Only `en_core_web_sm` is installed (a `uv` dependency from its GitHub wheel); a language without a model gets `spacy.blank`, which has no lemmas or entities, so every surface form becomes its own lemma.
- Dropped: stop words, anything not all letters (punctuation, numbers, "--"), parts of speech PROPN, INTJ, NUM, SYM, X, and entities PERSON, NORP, FAC, ORG, GPE, LOC. Proper nouns go too, because character names are often missed by NER.
- Lemmas are lowercased. A lemma with Zipf 0 (wordfreq has never seen it) is dropped: in subtitles that is nearly always a typo, a name or a made-up word.
- The thresholds and the cap of 150 are settings (`zipf_thresholds`, `candidate_cap`) with the spec's starting values. Tuning them from quiz results is left until there are quiz results to tune from.
- Cap: the runtime (by cue index of the first occurrence) is cut into 10 parts; candidates are taken in turn from each part, rarest first, until the cap is reached. So a dense first act can't use up the whole budget.

## 2026-10-08 · Expression pass (P2-2)

- `sidecar/expressions.py` with the spec's prompt in `sidecar/prompts/expression_pass.txt`. `windows(cues)` makes runs of 40 cues starting every 35; `find(llm, window, profile)` asks the model for one window; `check(items, cues, known)` keeps only real ones.
- The lines sent are `[index] text` with sound descriptions, songs and speaker labels blanked and line breaks flattened to spaces. Lines left empty are not sent.
- Substring check: case-insensitive, and any run of whitespace in the expression matches any run in the line, because the model saw the line flattened. Text not in the line it names, or a line that doesn't exist, is dropped and logged.
- Expressions are grouped by their lowercased text (so overlapping windows don't double them), then every cue containing that exact text becomes an occurrence; the first is the card's context. Inflected repeats ("pull it off" vs "pulled it off") are not matched.
- Results have the same shape as word candidates plus `type`, so the card pass handles both alike. Word and expression candidates are not merged: "pulled" can have a word card and "pulled it off" an expression card.

## 2026-10-08 · Card pass (P2-3)

- In `sidecar/cards.py`, next to the single card: `items_for(candidates, cues)` builds the inputs (id `c<cue>-<n>`, n = the candidate's place in the list, so ids are unique per analysis), `batches(items, profile, context_length)` groups them and `card_batch(llm, batch, profile)` runs one group.
- Batches hold at most 25 items. Size: the system prompt + each item's JSON at characters ÷ 4, plus 250 tokens per item for its card in the reply, must fit the `context_length` setting (default 8,192, which gives full batches of 25). With a small context batches shrink below 15 rather than overflow; one item always goes through.
- A card the model returns for an id that wasn't sent is ignored. An id missing from the reply, or every id of a batch that failed as a whole (invalid after the fix-up retries, or a timeout), is retried alone through `single_card` up to 2 times, then logged and skipped. A non-output failure on a single item (server down, HTTP error) is raised, so the job stops instead of failing every remaining item.
- `keep: false` cards come back as `None` so the job can record that the item is done and drop it.
- `single_card` now raises `InvalidOutput` (a kind of `LLMError`) when the reply has no card for the id, so the pass can tell bad output from a dead server; `/cards/single` still answers 502.
- Checked on the local Ollama: `llama3.1` returned all 5 cards of a batch in one call.

## 2026-10-08 · Analysis job (P2-4)

- `sidecar/analysis.py`. Order: word candidates once for the whole file, then window by window (the expression pass's 40-line windows): find the window's expressions, then make cards for the words and expressions whose first line falls in it (from that window's first line up to the next window's first line). So the first cards arrive after one expression call and one card batch instead of after the whole expression pass, and cards come in time order.
- Cache key: SHA-256 of media id, subtitle content hash, target and native language, level, model, prompt version and profile id. `POST /analysis/start {source_id}` finds or creates the row; a `done` row is returned as is, anything else (running after a crash, failed, cancelled) is resumed.
- Resume: migration `002_analysis_steps.sql` adds `analysis_steps (analysis_id, key, data)`. Saved as they finish: `words` (the candidate list, so a resumed run works on the same list even if known words changed meanwhile), `expr:<window>` (the model's validated output for that window) and `item:<id>` for every card item handled, kept or not, written in the same transaction as its cards. On restart everything saved is replayed without calling the model, so the job continues with the first unsaved batch. Item ids are numbered across the windows in a fixed order, so they're the same on every run.
- A window whose expression output stays invalid after the retries is logged and saved as empty. Any other failure (server down, timeout on a single item) stops the job as `failed`; the next start resumes it.
- Events (`GET /analysis/{id}/events`, SSE): `{"type": "progress", "step": "words" | "expressions" | "cards", "progress": 0–1, "cards": saved so far}`, `{"type": "cards", "cards": [...]}` with each newly saved batch, and a final `{"type": "status", "status": "done" | "failed" | "cancelled", "error"?}`. Someone connecting late gets the latest progress event first; cards saved before that come from `GET /analysis/{id}/cards`, which returns status, progress and every card with its occurrences (`cue_idx`, `start_ms` from the cues).
- `POST /analysis/{id}/cancel` cancels the task, which drops the request in flight.
- Cards store our term, lemma and type (word, or the expression pass's type), not the model's, so they match the candidate and the known-words table.
- **Ceilings:** jobs run one request at a time (the `max_parallel_*` settings aren't used yet). Ollama's OpenAI endpoint can't set the context size and its default here is 4,096 tokens, while batches are sized for the 8,192 setting, so long batches can be cut off on Ollama. The spec's fix is the native `/api/chat` with `num_ctx`.
- Checked with a real film's subtitles (2,278 lines, 150 word candidates) on Ollama `llama3.1`: `kill -9` of the sidecar mid-run, then a restart and start, left every saved row untouched and carried on from the next window and item.
- **Model quality matters a lot here.** `llama3.1` (8B) marks almost every card `keep: false`, even "zucchini" for a B1 learner, so few cards survive, and its expression pass returns whole sentences, which pass the substring check because they are in the line. `gemma4:31b` gets both right (only "bit her on the ass" from the same lines, correct translations, cards kept) but needed about 6 minutes for two small calls on this machine.

## 2026-10-08 · Pre-watch screen (P2-5)

- A file now opens paused behind the pre-watch screen (`app/lib/prewatch.dart`), a glass panel centred beside the side panel. It is shown on every open, also when the analysis is already done, because it carries the estimate and Start watching. "Skip quiz" and "Start watching" both close it and start playback; Skip quiz only shows while there are questions left.
- The app's side of the analysis is `Analysis` (`app/lib/analysis.dart`): it starts or resumes the job when the target-language subtitles have loaded, listens to the events before loading the saved cards (repeats are dropped by card id), and reloads once the job ends to catch anything saved while the stream was connecting. Opening another file or picking another subtitle source cancels the job; the next open resumes it.
- Quiz: one card at a time in time order, the term and its first line with the term highlighted, no translation. "I know it" (K or →) and "I don't know" (D or ←) save `known` / `unknown` with `POST /words/status {lemma, status}`. Cards answered before (they come back with `status`) aren't asked again. Unanswered cards get no row: no status counts as unknown, so they still get markers. While the screen is up, the player's own shortcuts are off.
- Comprehension estimate = 1 − (occurrences of rare content words not marked known) ÷ (all content words). "Content words" are the tokens the candidate filter keeps before the frequency test; "rare" means below the level's threshold (Zipf 0 excluded, as in the filter). Words more common than the threshold count as known, since the filter treats them that way too. The sidecar saves the counts with the word candidates (`analysis_steps` key `content`) and returns them in `GET /analysis/{id}/cards` as `comprehension: {total, unknown: {lemma: count}}`; the app recomputes as answers come in. Shown with one decimal, because one word moves it by hundredths of a percent in a full film.
- With no target-language subtitles the screen says so; speech recognition (P2-8) will be offered there. With no model chosen, it shows the sidecar's message and an "Open Settings" button.
- Checked on a virtual display with a film's subtitles and `llama3.1`: cards appear in the quiz while the analysis runs (81.x% for a B1 learner), and K, D and → save the right status.

## 2026-10-08 · Timeline markers (P2-6)

- One marker per occurrence of every card whose lemma isn't `known`, at the line's start plus the subtitle offset (player time). They come from the app's `Analysis`, so they appear as batches are saved and disappear as soon as a word is marked known.
- Grouping (`app/lib/markers.dart`, tested): markers sorted by time; one joins the current group while it is less than 8 px right of the group's first marker, so no group is wider than 8 px. The group is drawn at the members' mean position. Recomputed for the bar's width on every rebuild.
- Style: a word is a 3.5 px dot in `accentSoft`; an expression is a diamond in `expression` amber. A group of several is a bigger dot or diamond with the count inside (99+ at most), and it's a diamond only if every member is an expression. Markers sit on the track under the playhead.
- Hover within 6 px of a marker shows the words (each once, at most 8, then "+n more") and the first time, in a label above the bar (an `OverlayPortal`, since the glass panel clips its children). The pointer becomes a hand.
- Clicking within 6 px of a marker seeks to 2 s before the group's first line; anywhere else on the bar seeks there as before.

## 2026-10-08 · Cards during playback (P2-7)

- The player watches its position and notices when playback enters a new line (cue time, so the offset counts). If the line has occurrences of cards whose word isn't known, the first time a card is heard its full card goes into the Feed; later occurrences post a "Seen again · term · time" chip (click: replay that line). Each occurrence is posted once per opening of the file, so seeking back over a scene posts nothing new. Nothing is posted while the pre-watch screen is up.
- Landing in the middle of a line after a seek counts as entering it; jumping over lines posts only the one you land in.
- Auto-scroll is the Feed's existing rule: it follows new items unless you've scrolled up. The Cards tab shows cards and chips.
- **Pause on unknown words** is a toggle on the control bar (hand icon, accent when on), saved as the sidecar setting `pause_on_unknown` (default off). When on, playback pauses on entering any line with an unknown word, also one already posted; Space resumes. It pauses at the first position update inside the line, a fraction of a second after its start.
- Cards in the Feed (from the analysis or made on demand) get "I know this", which marks the lemma known: its markers disappear and it stops posting.
- Clicking a word in the overlay still asks for an on-demand card even when the analysis has one for it; matching a clicked surface form to an analysis card (inflections, expressions) is left for later.
- Marker hover labels near either end of the bar are anchored to that end, so they stay on screen.

## 2026-10-08 · Speech-recognition subtitles (P2-8)

- `sidecar/transcribe.py` with faster-whisper on the CPU (`int8`). No CUDA libraries are installed here, so the GPU isn't used; on this machine `small` does the 11 s JFK clip in about 2.5 s. GPU support would need the cuBLAS and cuDNN wheels (over 1 GB).
- `av` is pinned below 14: faster-whisper 1.2.1 passes `metadata_errors` to `av.open`, which PyAV 14+ no longer accepts.
- **Network:** the model for a size is downloaded from Hugging Face the first time that size is used (small ≈ 460 MB), into `<data-dir>/whisper`; the screen says "Downloading the speech model (first time only)". After that it loads with `local_files_only`, so there are no further requests, and Hugging Face telemetry is off. This is the one network call besides the LLM endpoint, and it only happens when the learner asks for speech recognition.
- Model size is the setting `whisper_model` (small by default; medium, large-v3), picked next to the button.
- `POST /transcribe {media_id}` starts it in the target language (or answers `done` with the source when this file, size and language were done before); `GET /transcribe/{media_id}/events` streams `{"step": "download" | "recognize", "progress", "seconds_left"}` and a final status whose `done` carries the new source; `POST /transcribe/{media_id}/cancel`. The time left is extrapolated from the time so far.
- Cancelling can't stop the worker thread mid-window; it checks between segments and stops there. Checked: the sidecar is idle within a few seconds of cancelling, and nothing is stored.
- Result: a subtitle source `kind: whisper`, `locator` = model size, cached by `whisper:<media_id>:<size>:<lang>`, cues with `words_json`. `/media/open` lists it, `/subtitles/load` reads it back (with `words`), and the app picks it by default after external and embedded text tracks.
- Segments longer than 84 characters or 7 s are cut between words, recursively near the middle by characters, preferring a cut after a comma or full stop ("And so, my fellow Americans," / "ask not what your country can do for you.").
- App: the pre-watch screen, when there are no target-language subtitles, offers "Make subtitles from the audio" with the size, then progress, time left and Cancel. The tracks menu has the same item. When it finishes, the new source loads and the analysis starts by itself. Subtitles are hidden while the pre-watch screen is up, since the panel can cover them.
- Not done: markers on the exact word using the word timings. Markers sit at the line's start, as for other subtitles.
- `tools/make_test_media.sh` now also makes `speech_jfk.mp4`. Checked in the app: speech → 3 lines with word timings → analysis → quiz.

## Sidecar restructure (2026-10-11)

- The sidecar is split into `routes/ → controllers/ → repositories/ + services/`, with `jobs/` for background work and `database/` for tables and migrations. Plan and reasons: [SIDECAR_REFACTOR.md](SIDECAR_REFACTOR.md); map of the code: [SIDECAR.md](SIDECAR.md).
- SQLAlchemy 2 (sync sessions) and Alembic replace `sqlite3` and the `PRAGMA user_version` runner, so the sidecar isn't tied to SQLite. The schema starts again at one revision, `0001`; databases from the old runner aren't upgraded (none were released), so delete a dev database once.
- "Analysis" is now a **deck**. Cards are created untranslated when words are picked and translated chunk by chunk starting at the playhead, so translation runs while the film plays and a reopened film only translates what is still pending.
- The hard-coded learner is gone: the learner comes from the `profiles` table (`GET/PUT /profiles/active`).
- Prompts and schemas are renamed after the services that use them: `card_translator`, `expression_finder`, `tutor`.

## Quiz first, translate after (2026-10-12)

- A deck is built in two steps. **Prepare** picks the words and finds the expressions, and sends every card untranslated, so the quiz asks about raw terms with their line. **Translate** starts when the quiz is over and translates only the cards answered "don't know". Plan: [QUIZ_FIRST_PLAN.md](QUIZ_FIRST_PLAN.md).
- "Start watching" and "Skip quiz" both end the quiz: preparing stops, and the words marked unknown so far are translated. Unanswered cards are never translated, so skipping with no answers translates nothing and the feed stays empty unless the learner asks.
- Deck status: `preparing` → `quiz` → `translating` → `done` (or `failed` / `cancelled`). Reopening a film whose deck isn't `done` goes back to the quiz with the unanswered cards.
- The card prompt no longer has `keep` (the model judging the learner already knows a term): the learner said they don't. `PROMPT_VERSION` is 2, so old decks are rebuilt.

## 2026-10-13 · Design managers (ARCH-058/059)

- `app/lib/theme.dart` (`Tokens`) is gone. Design values live in `app/lib/core/design/`: `ColorManager` (color_manager.dart), `AppSize` (sizing_manager.dart), `AppRadii` (radii_manager.dart), `AppText` + `FontConstants` (typography_manager.dart), `cinemaGlassTheme` (theme_manager.dart). Importers use `package:learnflex/core/design/...`. Every rename kept its value.
- `glassBlur` (22.0) is declared as `ColorManager.glassBlurSigma` for now; ARCH-059 moves it to `AppBlur.panelSigma` in a new blur manager.

## 2026-10-14 · Feature-first app layout, DI modules and Bloc state

- The app's features live in `app/lib/features/<name>/{domain,data,presentation}`: `profiles`, `vocabulary`, `review`. Code that is not a feature goes to `app/lib/core/`: `widgets/` holds the clip player and the highlighted line (both used by two features), `state/unset.dart` holds the sentinel that lets a `copyWith` tell "keep" from "clear".
- Inside a feature's `domain/`, `entities/` holds its value types and `repositories/` its interfaces; any other domain code — a parser, a level-to-count table — sits at the `domain/` root, one concept per file. `profiles/domain/known_words.dart` is what that feature means by known words (`wordsFrom`, `knownWordsByLevel`).
- The levels are declared once. `profileLevels` is gone: the keys of `knownWordsByLevel` are the levels a learner can pick, and a screen reads them from there. What actually validates a level is the sidecar's `LEVELS` (a bad one is a 422), so the app's copy is a UI list, not the authority.
- Each feature registers itself in its own module (`registerProfilesFeature(sl)`, …) and `core/di/injection.dart` composes them. The sidecar's module is `core/sidecar/sidecar_di.dart` (`registerSidecar(sl)`), beside the launcher and client it registers; it imports no feature, so core does not depend on any of them.
- A registration module is named after the thing it wires and sits next to it (`features/review/review_di.dart`, `core/sidecar/sidecar_di.dart`). `core/di/injection.dart` is the one exception: the composition root that calls every module.
- State is Bloc. `ProfilesCubit` is provided once, above `MaterialApp`, so pushed routes and dialogs see the same active learner; `VocabularyCubit`, `ReviewCubit` and `KnownWordsCubit` belong to one screen and are created by its route (`vocabularyRoute()`, `reviewRoute()`). A dialog is built on the app's navigator rather than under its screen, so the export dialog gets its cubit through `BlocProvider.value`.
- Inside a feature's `presentation/`: state holders and their states sit in `cubit/` (`profiles_cubit.dart` with `profiles_state.dart`, one pair per cubit, the state class in its own file), widgets that are not a screen sit in `widgets/`, and the screen with its display helpers stays at the `presentation/` root. The folder names follow the Bloc tutorials: `cubit/` for a cubit, `bloc/` with events for a Bloc. Tests stay flat under `test/features/<name>/`, named after the file they cover.
- Features talk through interfaces they declare — `ProfilesRepository`, `VocabularyRepository`, `ReviewRepository` — implemented in `data/` over `SidecarClient`. Those implementations map transport errors with `toFailure`, and `messageFor` turns any error into the single line a screen shows. Review reads the vocabulary's `VocabEntry`; the vocabulary cubit takes the review repository for its due count. Neither replaces the other's implementation.
- Two kinds of failure, told apart on purpose: a list that will not load is state (`VocabularyState.error`, shown in place of the list), while a single action that fails returns its message for a snackbar, so one bad tap does not take the list away. The export dialog keeps its own error, because it stays open.
- No screen builds its own model or sends HTTP any more, including the player's Save, which now goes through `VocabularyRepository`.
- `VocabEntry` and the cubit states are immutable (`copyWith`), so an optimistic status change is a new value rather than a mutated field.
- Tests moved with the code to `app/test/features/...`, with cubit and repository tests next to the screen tests; `bloc_test` is in use.
- Not moved: the player's own widgets (`glass.dart`, `card_view.dart`, `feed.dart`, `overlay.dart`, `prewatch.dart`, `analysis.dart`, `subtitles.dart`, `speech.dart`, `settings_screen.dart`, `markers.dart`, `languages.dart`) stay at `app/lib/`. They are the player's, and folding them into `core/`/`features/` is a change of its own.

## 2026-10-14 · Comment convention

- A comment says what the code is and, where it helps, what goes in and what comes out. It does not say how it was written, why the author chose it, or what other code should do.
- No reference to another file, task id or spec section unless the reader needs it to use the thing being documented (`[playable]`, "the API takes"). No "as in the mockup", no "(P3-2)", no "ponytail:".

## 2026-10-14 · Import order

- `directives_ordering` is enabled: `dart:` imports, then `package:`, then relative ones, alphabetical inside each run. The tree already passes; the rule keeps the order honest while imports are edited across many files.

## 2026-10-14 · Shared glass and clock out of the player file

- `glass.dart` is split: the surface widgets the features use (`GlassPanel`, `CtlButton`, `Backdrop`, `PillButton`, `FilterPill`, `ActionPill`, `Tag`, `Eyebrow`) live in `core/widgets/glass.dart`. `lib/glass.dart` keeps the player's own pieces (`PillTabs`, `ControlBar` and its timeline, `SubSource`, `sameSource`, `speeds`) and imports the core file, so features and `core/` no longer import a root player file.
- `clock(Duration)` moved to `core/format/clock.dart`: the player, `card_view`, `feed` and the vocabulary row all show cue times.

## 2026-10-14 · No hard-coded design values in the app

- The app's screens pass no raw color, radius, font size, gap or size to a widget. Everything comes from `core/design/`: `ColorManager`, `AppScale`, `AppSize`, `AppRadii`, `AppFontSize`, `AppLineHeight`, `AppLetterSpacing` and `AppOpacity`.
- `ColorManager` gained the backdrop and clip placeholder gradients, the avatar palette, the known-status green, the white fills (`.04`–`.08`), the extra scrims and the popup surface the marker list uses. `AppFontSize`, `AppLineHeight` and `AppLetterSpacing` are the type scale; `AppScale` grew the raw steps the screens used.
- Still literal on purpose: gradient geometry (centers, radii, stops), blur sigmas (they wait for the blur manager), alphas derived from a semantic color (`accentSoft` at 50%, …), and text-behavior numbers such as `minLines`/`maxLines`.

## 2026-10-14 · Font, text-style and route managers

- `core/design/` gains `font_manager.dart` — `FontConstants`, `FontWeightManager`, `AppFontSize`, `AppLineHeight`, `AppLetterSpacing` — and `styles_manager.dart` — `AppTextStyles`. `typography_manager.dart` is gone, and the Arabic-aware `AppText.arabic` is now `AppTextStyles.arabic`.
- `AppTextStyles` holds the five weights the app draws with (`light`, `regular`, `medium`, `semiBold`, `bold`, each taking a size and a colour when the call needs one), the sizes a line takes on its own (`sized`), and the styles that recur: `muted`, `mutedAt`, `readout`, `error`, `italic`, `onPicture`, `tag`, `eyebrow`, `levelTag`, `mono`, `arabic`. A style only one widget uses stays with that widget.
- No widget names a font size, a weight, a family or a shadow of its own any more. The family comes from the theme; only `mono` and the Arabic fallback list name one, which is why `fontFamily: 'Outfit'` stopped appearing at the call sites.
- The move changed no value. Sizes, weights, colours, line heights, letter spacing, font features and shadows were read out of the tree before and after and compared.
- `app/lib/routes_manager.dart` holds `Routes` (`/vocabulary`, `/review`) and `RouteGenerator.onGenerateRoute`, which builds each screen with the cubit that lasts as long as the visit. `vocabulary_route.dart` and `review_route.dart` are deleted: the player pushes `Routes.vocabulary`, and the vocabulary screen pushes `Routes.review` with the learner's reading direction as the argument. A name no screen answers to throws `FlutterError`, so a typo shows up at once.
- The routes manager sits at `app/lib/`, not in `core/`: it imports every feature, and core imports none. `test/routes_manager_test.dart` pushes both names through the generator.

## 2026-10-14 · Gradient manager

- `core/design/gradient_manager.dart` holds `AppGradients`: the indigo and plum backdrop glows and the clip placeholder, each with its colours, its alignments, its radius and its stops. The backdrop and the clip view ask for one by name. The color sweep left this geometry literal and named this file as where it would go.
- The geometry stays a number inside the manager rather than an `AppScale` step. An alignment factor, a radius multiplier and a stop mean something only inside the gradient they belong to, unlike a gap or a corner radius.
- The three gradients resolve to the same colours, alignments, radii and stops as before the move.

## 2026-10-14 · Languages manager

- `lib/languages.dart` held two unrelated things, so it is gone. `core/strings/languages_manager.dart` holds `Languages`: the names a profile can pick (each in its own language), the right-to-left set, `name(code)`, `isRtl(code)` and `normalize(tag)`, which turns an MKV tag (`eng`, `en-US`, `EN`) into the ISO 639-1 code the app works in. A code the app does not know is its own name, and an unknown tag comes back lower case.
- `defaultSource` moves to `subtitles.dart`, beside the cue helpers and the tokenizer: which track to play is a step of the subtitle pipeline, not a fact about a language.
- `test/languages_test.dart` splits the same way. The table, the names and the RTL set are `test/core/strings/languages_manager_test.dart`; the default-source cases sit with the other subtitle tests. The app's language codes are still the sidecar's and a film's tags are still normalized into them, so no stored profile changes.

## 2026-10-14 · Strings manager

- The interface's own words live in `core/strings/`. `l10n.dart` holds `defaultLanguage`, `interfaceLanguages` and `context.l10n`, a `BuildContext` extension over the generated `AppLocalizations`. The wording is not Dart: `lib/l10n/app_en.arb` and `app_ar.arb` are the source of truth, one file per language, and `flutter gen-l10n` turns them into `AppLocalizations` under `lib/l10n/`. The generated files are gitignored — `flutter pub get` and every build write them — so nobody edits them by mistake.
- A key names a line, not a widget. Two places that say the same thing share one key (`save` is one key), and a line whose value would repeat another key's is a key the other place should have used.
- Not translated, because it is data the app did not write: a term, a film's title, a learner's name, a clock reading, a failure's message from the sidecar. Those are `{placeholders}` placed into the line, and each line's `@key.placeholders` metadata declares them, so gen-l10n type-checks every call site.
- Nine lines that read differently at different counts became ICU plurals in one key (`cards`, `wordsFromFile`, `intervalDays`, …), which is the thing the ARB format is for: English writes the two forms it uses and Arabic all six of its own (zero, one, two, few, many, other), instead of the app choosing between two flat strings.
- English is the template. A language the app does not ship has no ARB file and no place in `interfaceLanguages`, and `AppLocalizations` answers the template for a locale it has none for.
- The interface language is separate from `Languages`, which stays the learner's target and native languages. Both live under `core/strings/`, and neither is derived from the other.
- The player's own widgets and the feature screens take their words from `context.l10n`: `glass.dart`, `card_view.dart`, `feed.dart`, `prewatch.dart`, `settings_screen.dart`, `speech.dart`, `main.dart`, the profiles, vocabulary and review screens, and the OS file-dialog labels. What stays literal is a log line (`debugPrint`), a separator (`' · '`), and a readout built from numbers (`'$w×$h'`, `'${clock(a)} / ${clock(b)}'`).
- Four readers have no `BuildContext` to read from. `failure_mapper` writes a transport failure's own message, which is data like the sidecar's errors; `vocabulary_labels`, `review_intervals` and `Speech` take the `AppLocalizations` they need as an argument, and so do the static label helpers in `glass.dart` and `main.dart`. `Speech` holds the one it was made with, which is one per file opened.
- `test/l10n/arb_test.dart` holds the ARB files to each other: every language carries every line, no line is blank, each line declares the placeholders it fills in, and the shipped languages are exactly the ones `AppLocalizations.supportedLocales` offers.

## 2026-10-14 · Interface language

- Each language is its own file, and the file is an ARB one: `lib/l10n/app_en.arb` and `app_ar.arb`. A change to one language is a change to one file, and no file grows with the number of languages. `interfaceLanguages` in `core/strings/l10n.dart` names the codes the app ships, and a language with no ARB file is not one of them.
- The interface language stops being a constant and becomes a feature, `features/settings/`, in the shape every other feature has: `InterfaceLanguageRepository` (domain) with `load`/`save`, `InterfaceLanguageApiRepository` (data) over `GET`/`PUT /settings`, `InterfaceLanguageCubit` and an `Equatable` `InterfaceLanguageState` (presentation), and `registerSettingsFeature` (DI). No `ValueNotifier`: the state layer is BLoC, as everywhere else.
- The cubit is a lazy singleton, not a factory, because an app has one interface language. `main` calls `sl<InterfaceLanguageCubit>().load()` before the first frame so the interface never flashes a language it is about to leave, and provides it with `BlocProvider.value`; `MaterialApp` sits in a `BlocBuilder` on it, so the state is the whole of the language and the rebuild is the whole of the redraw. The picker is a `BlocBuilder` too.
- The choice is saved as `ui_language` in the sidecar's settings, beside `pause_on_unknown` and `whisper_model`. That is the store the app already has; no `shared_preferences` and no new dependency. A device preference is not a profile's, so it stays out of the profile tables. A sidecar that will not answer, a value the app does not write, or a failed save all leave the fallback standing rather than stopping the app or undoing the switch.
- Arabic is written right to left; the words a learner meets — a term, a film's title — are still data, not translations.
- Right-to-left comes from `flutter_localizations` (`GlobalWidgetsLocalizations` reads the `locale`), added from the Flutter SDK rather than the reference project's `easy_localization`. `MaterialApp` takes `locale`, and its `supportedLocales` and `localizationsDelegates` from `AppLocalizations`, which carries the three global delegates with it. Only text direction mirrors for now: the player positions its panels physically (`left`/`right`), so the layout does not flip, and moving it to `start`/`end` is a separate change.
- The picker is a row of chips at the top of the provider settings dialog, each naming a language in that language (`Languages.name`). It is the interface's own setting, so it sits above the language-model section, not inside it.
- `test/l10n/arb_test.dart` holds `interfaceLanguages` and the ARB files to each other. `test/features/settings/interface_language_api_repository_test.dart` covers the saved value, the fallback and a mapped `Failure`; `interface_language_cubit_test.dart` covers load, an unreachable sidecar, a switch, a save that fails and an unknown code; `injection_test.dart` covers the module. `sidecar/tests/test_settings.py` covers the default and the round trip. The widget tests pump `AppLocalizations.localizationsDelegates` for English, because `context.l10n` has nothing to read without them.

## 2026-10-15 · Route names move to core

- `Routes` and `PlayerRequest` move from `lib/routes_manager.dart` to `core/routing/routes.dart`. They are the vocabulary a screen pushes with — the names and the argument shape — and they import nothing, so a feature can name a route without importing the app root. `lib/routes_manager.dart` keeps `RouteGenerator`, the composition root that turns a name into a screen and imports every feature; it is the one file that must know them, which is why it stays at `lib/` and not in `core/`.
- The library and vocabulary screens now import `core/routing/routes.dart` instead of the root file, so no feature depends on the app shell. `main.dart` imports both: the names for its own push, the generator for `MaterialApp`.
- `PlayerRequest` is the one argument the routes declare; the library builds it as a record literal, so the name is what the generator reads rather than a type the screens import.
- Unchanged: the generator still imports `main.dart` for `PlayerScreen`, so the cycle between the two root files stays until the player leaves `main.dart` — a separate change.

## 2026-10-15 · The player leaves main.dart

- `PlayerScreen`, its state, `PlaybackError`, `DemoJob` and `videoExtensions` move from `lib/main.dart` to `lib/player_screen.dart`. `main.dart` keeps the app shell: `main`, `LearnflexApp` and `_Splash`.
- `lib/routes_manager.dart` imports `player_screen.dart` instead of `main.dart`, so the cycle between the two root files is gone. `main.dart` no longer imports the route names: the only push that used them was the player's.
- The player stays at `lib/`, beside its own widgets (`glass.dart`, `card_view.dart`, `feed.dart`, `overlay.dart`, `prewatch.dart`, `analysis.dart`, `subtitles.dart`, `speech.dart`, `settings_screen.dart`, `markers.dart`). Folding them into a `features/player/` is still a change of its own; this only takes the screen out of the shell.
- `DemoJob` is unused — a Phase 0 check whose real jobs never came. It moves with the player unchanged; deleting it is a separate change.

## 2026-10-15 · Border and shadow managers

- `core/design/` gains `borders_manager.dart` — `AppBorders` — and `shadows_manager.dart` — `AppShadows`. This is the borders and shadows half of ARCH-057; the blur manager is recorded below.
- `AppBorders` owns the line: its colour, its width and which sides it draws on. Named sides (`hairline`, `caret`, `quiet`), named borders (`glass`, `level`, `checkbox`, `ring`, `aboveRow`, `betweenRows`, `quote`) and named shapes (`stadium`, `circle`, `none`, `menu`, `option`, `grade`, `input`, `inputFocused`, `tile`). Two builders cover the outlines whose colour is the piece that changes with the state: `around(Color)` and `stroke(Color)`.
- A corner radius is not a border. `AppRadii` keeps owning those, and `BorderRadius` stays at the call site; the manager only fixes the line that runs along it.
- `AppShadows` owns the fall, the blur and the spread of a shadow: `lift` (a lifted thumbnail or an open menu), `liftOutline`, `focusRing` and `onPicture` (the text shadow that was literal in `AppTextStyles.onPicture`). The colour stays a `ColorManager` token, and the menu's `shadowColor`/`elevation` still read `ColorManager.liftShadow` and `AppScale.s16`.
- Only `lib/` is held to it, the way the design tokens and the icon catalog are: `test/core/design/borders_manager_test.dart` fails on any `Border`, `BorderSide`, `BorderDirectional`, `InputBorder`, `OutlineInputBorder`, `RoundedRectangleBorder`, `StadiumBorder` or `CircleBorder` outside `borders_manager.dart`, and `test/core/design/shadows_manager_test.dart` fails on any `BoxShadow` or `Shadow` outside `shadows_manager.dart`. The `shadows:`, `boxShadow:` and `shadowColor:` arguments are not banned — their values come from the manager — and `BorderRadius` is not a border.
- Every call site under `lib/` reads one of the two managers. `core/widgets/glass.dart`, `lib/glass.dart`, `lib/feed.dart`, `lib/card_view.dart`, `lib/prewatch.dart`, `lib/player_screen.dart`, the library widgets, the profile widgets, the review screen and the vocabulary row all changed.

## 2026-10-15 · Blur manager

- `core/design/blur_manager.dart` holds `AppBlur`: the last of the three managers ARCH-057 asked for. `ColorManager.glassBlurSigma` is gone, and the two sigmas that were still literal in widgets (9 in `overlay.dart`, 6 in `glass.dart`) are gone with it.
- `AppBlur` names the sigmas — `panelSigma` (22), `subtitleSigma` (9), `glowSigma` (6) — and the filters built from them: `panel` and `subtitle` are `ImageFilter`s for a `BackdropFilter` or an `ImageFiltered`, and `glow` is the `MaskFilter` painted behind the timeline knob. A blur's colour, where it has one, stays a `ColorManager` token; the manager owns the sigma and the filter.
- `core/widgets/glass.dart`, `profile_picker.dart` and `overlay.dart` no longer import `dart:ui` for an `ImageFilter`; they ask `AppBlur` for one, and `glass.dart` asks for `AppBlur.glow`.
- `test/core/design/blur_manager_test.dart` fails on any `ImageFilter.blur` or `MaskFilter.blur` under `lib/` but the manager — the same guard the borders and shadows use. `ImageFiltered(imageFilter: AppBlur.subtitle)` is fine: it takes the filter the manager built.

## 2026-10-15 · Where a design value's name lives

- A manager holds the design vocabulary, not every number in the app. Where a value's name lives follows one question — who else needs it, and does it change with the design system? — and the answer sets the scope: a shared token in `core/design/`, a group in the same manager file for one feature (`LibrarySize`, `LibraryGradients`), or a named constant beside the widget, painter or algorithm that reads it (`static const _dashPeriod = 9`).
- Every rung ends in a name; only the scope changes. `maxLines`, a debounce delay and a painter's dash pattern stay with the widget that reads them, where the context explains the number; a value two screens must agree on goes to the manager. Moving a one-widget value up to `core/design/` costs a global surface and hides the context that justified it.
- A derived colour is a colour like any other, and `ColorManager` holds the finished colour rather than the alpha: `wordTagFill`, `expressionTagFill`, `knownStatusFill` and `learningStatusFill` replace the four `withValues(alpha:)` strengths the vocabulary's kind and status labels were drawn on.
- Arithmetic that appears once, beside the base token it derives from, stays at that site — it already reads in terms of that token. The one-off tints in `card_view.dart`, `feed.dart`, `overlay.dart`, `prewatch.dart`, `settings_screen.dart` and `glass.dart` are unchanged for that reason.
- Behaviour waits stay with their behaviour, which is what `AppMotion`'s own doc says: the search debounce is `VocabularyScreen._searchDelay`, the clip lead and tail are `VocabEntry`'s, the sidecar's retry is `SidecarLauncher`'s. `AppMotion` is the transitions vocabulary, where two transitions that should feel alike are the reason the value is shared.
- The rest of the tidy: `_DashedBorder`'s dash period, dash length and half-pixel inset; `_LogoPainter`'s grid, stroke width and bend radius; `Wordmark`'s gap; `_TimelinePainter`'s rail and loop-bar half-heights; `VocabularyScreen`'s load-more threshold; and the `maxLines`/`minLines` of the video title, the paste box, the note box and the ffprobe error.

## 2026-10-15 · Errors cross the repository boundary as a Result

- `fpdart` was declared in `pubspec.yaml` and used nowhere. `core/error/result.dart` is where it earns its place: `typedef Result<T> = Either<Failure, T>`, and `attempt`, which runs a request and answers `Right(value)` — or, on a throw, `Left(toFailure(error) ?? UnexpectedFailure(message: '$error'))`.
- The throw stops in `attempt`, inside the `data/` class. Every repository method answers `Future<Result<T>>`, in the `domain/repositories/` interface and in the implementation, and the five `_mapped` helpers that wrapped each call are gone: the wrap is the method's own body now. A method with nothing to answer answers `Result<Unit>`, so a caller always has an answer either way.
- An error no mapper knows is still a `Failure` — `UnexpectedFailure`, carrying the error's own text. A screen has to say something, and a cubit has no other channel.
- `messageFor` is retired. A `Failure` carries its type and its `message`, and the cubits read it directly with `result.fold`, a match on `Left`/`Right`, or `result.getOrElse`. `failure_mapper_test.dart` loses the two tests that covered the helper; `test/core/error/result_test.dart` covers `attempt` instead — a value, a known error, an unclassified one, and a `SocketException` that maps to `NetworkFailure`.
- `Either` was worth it where a call can fail and the caller must decide: the five repositories, their five cubits, and the player's one `saveCard`. `Option` was not adopted anywhere, and that was a decision, not an oversight: every nullable in the tree is either a widget's own state — the paste box's text, the picker's pending selection — or a field the sidecar already sends as `null`, and wrapping one of those in an `Option` moves the `null` check without adding a second caller that needs it.
- Parsing still throws. `LibraryFolder.fromJson`, `Profile.fromJson` and `VocabEntry.fromJson` cast, so a payload of the wrong shape throws a `TypeError` that `attempt` turns into an `UnexpectedFailure`; a total parser answering `Result` is a change of its own, and the payloads are the app's own sidecar answering the app's own request.
- `SidecarClient.send` and `SidecarLauncher.start` keep throwing. The client is the transport edge, where the exception still carries its status for `toFailure` to read, and the launcher's failure is a boot failure that the DI container already reports — `attempt` is where those become values.
- `core/error/result.dart` is the only file under `lib/` that imports `fpdart`, and it re-exports `Either`, `Left`, `Right`, `Unit` and `unit`. fpdart exports a `State` of its own, and importing it into a widget file shadows Flutter's — the narrow re-export is what keeps that from happening by accident.

## 2026-10-16 · The subtitle domain gets its entities

- `app/lib/subtitles.dart` was four unrelated things — the cue entity, two cue searches, the tokenizer and a text-direction helper — plus the default-source rule. It is gone. What it held is now under `features/subtitles/domain/entities/`: `cue.dart` (`Cue`, `lastStarted`, `activeAt`), `subtitle_token.dart` (`Token`, `tokenize`), `subtitle_source.dart` (`SubtitleSourceKind`, `SubtitleSource`, `defaultSource`) and `word_ref.dart` (`WordRef`). The cues themselves did not change: the two searches, the 8-cue overlap lookahead, the 1-minute break and the tokenizer's regex moved byte for byte.
- `isRtlText` is text presentation, not subtitle knowledge: the tracks menu's chat bubble asked `subtitles.dart` which way to draw an answer. It is `core/utils/text_direction.dart` — pure Dart, no `dart:ui`, no `Directionality` — and `test/core/utils/text_direction_test.dart` keeps the four assertions that pin it.
- A subtitle source was `typedef SubSource = Map<String, dynamic>`: nothing type-checked `{kind, locator, lang, codec, title, image}`, so a renamed key compiled and failed at runtime. It is `SubtitleSource` now, with `SubtitleSourceKind` for the three kinds the sidecar offers. Its `Equatable` `props` are `[kind, locator]` and nothing else — the same pair `sameSource` compared — so two labels of one track are one track and picking the same file twice is one menu entry. `sameSource` is deleted; `==` is the whole of it.
- `fromJson` stays on the entity, as it already is for `VocabEntry`, `Profile`, `ResumePoint` and `UpcomingWord`. There is no `data/models/` layer in this app, and a model that only re-declares the entity's fields is that layer's cost without its benefit: the cast still throws a `TypeError` on a malformed payload, and `attempt` is what turns that into a `Failure`. `Cue` and `SubtitleSource` each gained the factory they had inside `subtitles.dart`, unchanged.
- `defaultSource` moved into the subtitles domain rather than staying with `Languages`. `Languages` lives in `core/strings/languages_manager.dart`, and `core` may not import a feature — `test/core/architecture_test.dart` fails the build on it — so a `defaultSource` typed over `SubtitleSource` cannot sit beside `normalize`. It is a rule about subtitle sources, so `features/subtitles/domain/entities/subtitle_source.dart` is where it belongs anyway.
- `WordRef(cueIndex, line, token)` is the identity shift+click picks by, with a `key` getter producing the byte-identical `'cue:line:token'` string the selection map was keyed by. `wordKey` is gone from the app. `Set<WordRef>` and `Map<WordRef, …>` cannot drift apart, which two copies of one string format could.
- The tests moved with the code and grew: `test/features/subtitles/domain/entities/` holds `cue_test.dart` (the two searches plus the abutting-boundary and `fromJson` cases), `subtitle_token_test.dart` (contractions, Arabic, digits, a line with no words), `subtitle_source_test.dart` (equality on `kind`+`locator`, the wire round trip, and the four `defaultSource` rules) and `word_ref_test.dart`.
- `Cue` is an `Equatable`. `LoadedCues` and `SubtitlesState` both hold a `List<Cue>` in their `props`, and without value equality a list compares by the identity of its elements — two loads of the same source would read as two different states. The overlay's own guard is unaffected: it compares cue instances with `identical`, not `==`.

## 2026-10-16 · The subtitles get a port and a data layer

- `features/subtitles/domain/repositories/subtitle_repository.dart` declares `SubtitleRepository`, `SubtitleFilePicker` and `LoadedCues` — the source id a load answers, which word cards refer to, and the cues for it. There is no use-case layer: every other feature in this app has repositories and a cubit and nothing between them, and a class that only forwards to its repository would be that layer's cost without its benefit.
- `SubtitlesApiRepository` in `data/` answers `Future<Result<T>>` through `attempt`, so the throw stops at the seam and `toFailure` names it. A `SidecarException` becomes a `ServerFailure` carrying the exception's own `message` — which is what `SidecarException.toString()` returned, so the status line under the title reads exactly as it did. `SidecarException(503, 'boom')` is `ServerFailure(status: 503, message: 'boom')` and not a `NetworkFailure`: the sidecar answered, it just said no.
- Nothing is cached. A repeat load asks the sidecar again, which reads its stored rows back and answers the same `source_id`. The app holds no cues of its own between calls, so there is nothing to go stale.
- A subtitle file the learner picks is an ordinary external source, not an endpoint of its own: `loadExternalSubtitleFile` posts the same `/subtitles/load` body with `kind: 'external'` and `lang: null`. `SubtitleFilePickerImpl` opens the dialog and turns the picked file into a source — the codec from the last dot-segment of its name, the title from the whole name — and `externalSourceFor` is a named function beside it so that derivation is testable without a dialog.
- The dialog's words come from the caller. `pick` takes a `SubtitleFileTypeLabels` record because the dialog lives in the data layer and a data class has no `BuildContext` to read `context.l10n` from; the screen supplies `l10n.subtitles` and `l10n.allFiles`. The hard-coded `'Subtitles'`/`'All files'` the tracker issue asked for would have put untranslated English into a user-visible dialog.
- `PlayerScreen` takes `SubtitleRepository` and `SubtitleFilePicker` as constructor arguments, resolved in `routes_manager.dart` beside `SidecarClient` and `VocabularyRepository`. That is the composition root for navigation, and it keeps `sl` out of the widget while the widget still owns the decision of when to open the dialog and what to do with what comes back.
- `saveOffset` is a method of the same port, and `shiftSubtitles` awaits it instead of putting `PUT /media/{id}/offset` on the widget. The test is who owns the value: `offset` is the subtitles feature's state, so persisting it belongs there — `mediaId` is a parameter, not something the data layer caches behind the caller's back. Until a playback feature owns the media session, `mediaId` is a named argument on the three methods that need it.
- `sourcesFromOpenMedia` answers a plain `List<SubtitleSource>`, not a `Result`. It makes no request: the player has already opened the file, and the only thing that can go wrong is a malformed payload — which is what `SubtitleSource.fromJson` throws on, the same as every other entity here, and what `register`'s own `try` already catches.

## 2026-10-16 · SubtitlesCubit owns the subtitle state

- Ten fields of `_PlayerScreenState` — the sources, the main and native lines and their cues, the shift, the two display toggles, the status line, the loaded source id — are now `SubtitlesState`, and `PlayerScreen` has none of them. The screen reads what it needs through `context.read` or `context.watch`; it writes nothing.
- The state is a `Cubit`, not a `Bloc`. `SubtitlesEvent` is not in this app: every feature here is a `Cubit<State>` with named methods, `review_intervals.dart` and `vocabulary_labels.dart` are the precedent for pure helpers beside it, and a sealed event hierarchy would be a second state-management vocabulary for no gain.
- **`SubtitleStatus` is a sealed union of facts, not an enum beside a string.** The tracker issue had the bloc emit `'Loading subtitles…'` and `"Couldn't load subtitles: $e"` as literals. Every user-visible string in this app is a key in `lib/l10n/app_*.arb` read as `context.l10n.key`, and a cubit has no `BuildContext` — so the state says *what happened* (`SubtitleLoading`, `SubtitleLinesLoaded(count)`, `SubtitleEmpty`, `SubtitleLoadFailed(reason)`, `SubtitleShifted(offset)`, `SubtitleSpeechRunning(label)`, `SubtitleSpeechFailed(reason)`) and `presentation/subtitle_labels.dart` says what to write about it. One union instead of an enum plus a parallel string also means the two can never disagree about what is going on. Every case is an `Equatable`, so a change of status is a change of state and the header redraws.
- One string stays a string, on purpose: `SubtitleSpeechRunning(label)`. `Speech` already takes `AppLocalizations` and builds its own progress line, so its words are already the interface's by the time they reach the cubit. Everything else is a fact the view words.
- **Two request counters, not one.** `_mainRequest` and `_nativeRequest` each move when a load starts and are re-read after the `await`; a reply whose counter has moved on is dropped, as is one whose source is no longer the selected one. One shared counter would be wrong: `sourcesLoaded` starts the two loads back to back, so the second line would cancel the first line's reply in flight and the header would sit on "Loading subtitles…" forever. `clear()` moves both, which is what replaced the captured-media-path check — a file-level reset in one statement, and nothing needs the widget to still be mounted.
- `mediaId` is a named argument on `selectSource`, `selectNative`, `sourcesLoaded`, `loadExternalSubtitleFile` and `shiftOffset`. There is no playback feature yet, so nothing owns the media session; a parameter is explicit where the tracker issue's cached `_mediaId` field would have been hidden state in a `registerLazySingleton`. Each method returning early for a null `mediaId` is exactly the guard the widget had.
- `selectSource` and `sourcesLoaded` answer the `LoadedCues` they applied, or null when there was nothing to load or the reply was stale. That is what keeps the pre-watch analysis with the main line: `followAnalysis` closes the old one and starts the new one from the answer, and a stale or empty load starts nothing. `sourceId` is deliberately *not* cleared when the main line is turned off — a word card already in the panel can still be saved against the source it came from.
- `Speech`'s `onDone` answers a `SubtitleSource` instead of the sidecar's map. `Speech` already speaks the sidecar's wire format, so it is the right place to read it, and it is now the only file that turns that payload into an entity.
- `SubtitlesCubit` is a `registerFactory` like every other cubit; `routes_manager.dart` puts it above `PlayerScreen` beside the other per-visit providers. The screen keeps the two decisions that are the screen's: when to open the file dialog, and what the pre-watch analysis does with the cues that arrive.

## 2026-10-16 · The overlay belongs to the subtitles feature

- `lib/overlay.dart` is `features/subtitles/presentation/widgets/`: `subtitle_overlay.dart` (`SubtitleOverlay` and the private layer behind it) and `subtitle_word.dart` (`SubtitleWord`, the clickable word, which was `_Word` and is public now that it has its own file).
- `SubtitleOverlay` takes three arguments — `player`, `selected`, `onWord` — and reads `cues`, `showNative`, `nativeCues`, `offset` and `blur` from `SubtitlesState` through one `BlocBuilder`. The call site used to be the only place that knew a hidden second line was `showNative ? nativeCues : const []`, which is exactly the kind of decision a widget should not have to repeat.
- The layer behind it is still stateful and still subscribes to `player.stream.position` itself: a position tick costs nothing because the set of lines on screen is compared by instance, and a rebuild only happens when it changes (`docs/DECISIONS.md`, "Subtitle overlay (P1-8)"). Splitting the two is what lets the *what* come from the bloc while the *when* stays on the clock.
- The second line's direction is a fact about the learner, not about the source: it is `Languages.isRtl(activeProfile.nativeLang)`, read from `ProfilesCubit`. A subtitle source the sidecar found is very often untagged, so the source's own `lang` cannot answer it, and a tagged source that disagreed with the learner's own language would flip a line the learner reads in their own script.
- `SubtitleWord` takes the style it is drawn in as a parameter. The overlay owns `_main`, the same style the gaps between words are drawn in, and passing it means the word's three states — plain, hovered, picked — are variations of one style rather than a second copy of it that could drift.
- There is no widget test for the overlay. `SubtitleOverlay` needs a `media_kit` `Player`, which needs a real media backend; the cubit it reads is covered by `subtitles_cubit_test.dart`, the cue maths by `cue_test.dart`, and the tokenizer by `subtitle_token_test.dart`, and the overlay's own behaviour — the word spans, the RTL order, the blur until hover — is checked by playing a file.

## 2026-10-16 · What earns a use case

- `domain/usecases/` exists, and `PickDefaultSource` is the first thing in it. The rule it holds is "the main line is the target language, the second line is the learner's own from what the first one did not take, and an untagged file counts for the first but not the second" — domain knowledge that was sitting in `SubtitlesCubit.sourcesLoaded` as two calls and a filter.
- **The test for a use case: a decision that needs no state, no `BuildContext` and no side effect.** What it holds is something a cubit would otherwise have to know. `PickDefaultSource` qualifies: it reads a list and answers a pair of sources.
- What does not qualify, and why each was left out of this feature:
  - `LoadCues` and `SaveOffset` are one-line forwards to a repository method. They would add a file, a DI registration and an indirection to every call, and teach nothing — which is also how all five existing features already work: repository, cubit, no layer between.
  - `LoadExternalSubtitleFile` was the tracker issue's own answer, and it does not survive contact with the cubit. The issue wanted it so that presentation would not open the dialog. But once the picked source has to *join the menu* and *become the main line*, those are state transitions only the cubit can make, so the cubit makes them anyway — and what is left of the use case is `pick` followed by `load`, where `pick` is the port itself. A use case that cannot keep the decision out of the cubit is not earning the indirection.
- A use case that is a real decision, not a forwarder, is what the rest of the series should look for: `ReplayLine` chooses the cue to jump to and the rate to play it at, `AskQuestion` composes the body a streaming answer needs, `SavePosition` decides whether a position is finished. Each of those holds something a cubit would otherwise have to know.
- `PickDefaultSource` holds no state, so it is a `registerLazySingleton` — unlike the cubits beside it, which are `registerFactory` because they belong to a visit.
- The other five features were read against this test and none of them answers it. `ReviewCubit`, `VocabularyCubit`, `LibraryCubit`, `ProfilesCubit`, `KnownWordsCubit` and `InterfaceLanguageCubit` are a repository and a state, and the one decision in each is three lines that need the state they sit in — `LibraryCubit.open` resets the filter and the search when the folder moved, `VocabularyCubit.setStatus` puts the old status back when the save fails. Neither is knowledge a cubit should be spared; both are the cubit's own bookkeeping.
- Four things in the player's pre-refactor code were read the same way, and three of them fail for reasons worth keeping:
  - `PlayerScreen.markers` is pure and would pass — but it maps `Analysis.shown`, a `List<Map<String, dynamic>>`. A `BuildMarkers` use case today would be a domain type reaching into wire JSON, which is worse than the getter it replaced. It becomes a real use case the moment the cards become entities (ARCH-020), and not before.
  - `PlayerScreen.savePosition`'s "is this film over" is two lines and pure, but it is a *value*, not a decision: it belongs on a `PlaybackPosition` value object, which ARCH-030 already names.
  - `reachLine`'s "first time this word is heard → a card, later → a chip" is a real decision, and half of it is set mutation the cubit would have to be handed anyway.
  - `pickedWords` was the one that came back as *not a use case at all*. Its sort key — cue, line, word in the line — is exactly `WordRef`'s three fields, and the selection's value record was holding a second copy of them. `WordRef` now `implements Comparable<WordRef>` and the player sorts the keys, so the fields that name a word are also what put one before another and the two cannot disagree. `word_ref_test.dart` pins the order numerically, because as strings `10:0:0` sorts before `9:0:7`.

## 2026-10-16 · Word cards, chat and feed get their features

The third feature slice after the subtitles: `features/word_cards/`, `features/chat/` and
`features/feed/`, out of `lib/card_view.dart`, `lib/feed.dart` and the panel's fields in
`_PlayerScreenState`. `ARCH-020` to `ARCH-029` and `ARCH-072` asked for this; four things landed
differently, and this is where and why.

### The word card is a value

- `features/word_cards/domain/entities/word_card.dart` holds `WordCard`, `WordCardOccurrence` and
  `WordCardKey`. The card was a `Map<String, dynamic>` read in three files at once — the view read
  `c?['term']`, the pre-watch quiz read `card['type']`, the timeline read `c['occurrences']` — and a
  renamed key compiled and drew nothing.
- One entity serves both kinds of card, and the difference is in the fields rather than in the type.
  A deck card has an integer `id`, a `firstCueIndex` and its `occurrences`; a card made on demand has
  none of them and is translated by definition. `id` is `int?` because the single-card call answers
  with the *request* id the model was given (`"c12"`, a string), and that string is not an id.
- `lemma` falls back to `term`, which is the rule the sidecar applies itself when it copies a card
  into the vocabulary (`(card.get("lemma") or card["term"]).lower()`). One rule, written once per side.
- `toJson` is new, and it exists so `VocabularyRepository.saveCard` can be handed a card instead of
  whatever the sidecar happened to send. It writes everything `fromJson` reads, which is what makes
  the round trip close; `word_card_test.dart` asserts it.
- `saved` is on the card because the sidecar sends it, and the *entry* carries its own flag because
  saving one copy of a card must not quietly mark every other copy of it. That is the panel's
  business, not the card's.
- `occursIn(cueIndex)` and `expression` are on the entity because they are facts about a card: which
  lines it is heard in, and whether it is more than one word. Two rules that were written out
  longhand at each call site.

### The made-on-demand card is cached by the repository

- `WordCardRepository` answers four things: `cached(key)`, `cardFor(key)`, `remember(key, card)` and
  `forgetAll()`. `cached` is there because `FeedCubit.postCard` has to decide *whether to start a
  load* without making one — a word already asked for must not ask the model twice, which is the one
  behaviour `cardCache` existed for.
- `WordCardKey` is `(sourceId, cueIndex, term)` and compares **without case** while holding the term
  **as written**. That is what the old `'$id:${cue.index}:${term.toLowerCase()}'` string did: one
  cache entry for `Reckless` and `reckless`, asked for with whichever casing was clicked first. The
  fields are named now, so two files cannot disagree about the key.
- It is a `registerLazySingleton`: the cache is the point, and a container that re-made it per visit
  would make a second card for a word the learner had already read. `word_cards_di.dart` says so and
  `injection_test.dart` asserts it.
- `forgetAll` is `cardCache.clear()`: another learner's cards are written for their languages and
  level. It is reachable on its own (`FeedCubit.forgetCards`) because switching learner with no file
  open used to clear the cache and leave the feed alone.
- **`GetWordCard` from ARCH-020 was not written.** It would forward to `cardFor`, which is the test
  "what earns a use case" in this file rejects: a file, a DI registration and an indirection with no
  decision in it. The decisions that did earn one are `AskQuestion` below and, in the subtitles,
  `PickDefaultSource`.

### The analysis speaks `WordCard`, and `markers` stayed in the player

- `analysis.dart` parses the deck's cards into `WordCard`, so `shown` and `unanswered` are typed and
  `prewatch.dart`'s quiz reads `card.term`, `card.expression` and `card.firstCueIndex`. A malformed
  card still throws — `_cardsOf` casts — and `start()`'s own `try` is what turns it into a failure,
  as it already did.
- `firstCueIndex` is nullable, and `Analysis._add` sorts with a fallback because the sort is only ever
  over deck cards and every deck card names its line. The quiz's line lookup takes an `int?` and
  draws nothing for one that is not there.
- **`BuildMarkers` was still not written**, four issues after the note above predicted it. The blocker
  is no longer the cards: `Marker` is `lib/markers.dart`, beside `clusterMarkers` and its pixel
  arithmetic, and a domain use case cannot import a file at the root of `lib/`. `PlayerScreen.markers`
  now reads `WordCard` and stays a getter until the timeline's own issue (ARCH-039) moves that type
  into a domain.

### The chat is a port, a use case, and a cubit that owns only the answer

- `features/chat/` holds `ChatMessage` / `ChatRole`, the `ChatRepository` port with `AskRequest`, the
  sealed `ChatDelta` (`AnswerPiece`, `AnswerFailed`), `AskQuestion` and `ChatCubit`.
- **`AskQuestion` earns its place**: the position the answer is built from is *cue* time, not player
  time, because the sidecar may only use the lines that started before it — the spoiler rule in
  `sidecar/services/tutor/tutor_prompt.py`. The screen used to subtract the offset itself and to clamp
  a negative position at the call site. Both are one rule now, with a test, and the player reports
  the position it has and nothing about what to do with it.
- **The repository answers `Stream<Result<ChatDelta>>`, not a stream of events.** Asking does not close
  the stream, so a request whose answer is interrupted leaves the connection open —
  `SidecarClient.events` tears the request down only when the subscription is cancelled. Mapping every
  way this can fail (the transport, the status, a malformed event) onto the stream as its last
  `Result` is what keeps the throw below `data/`.
- `{"done": true}` is the one event that is neither a piece nor an error, and it draws nothing.
- `ChatCubit` holds `isAsking`, the answer so far and the last error, and nothing else: which tab the
  panel is on, what is picked in the subtitles and what the feed has said are all the feed's. A
  question asked while an answer is coming is dropped, so there is only ever one streaming answer.
- The whole answer is held as one string rather than appended piece by piece, so a late piece cannot
  leave a gap in the bubble.

### The feed is one append-only list of immutable entries

- `features/feed/domain/entities/feed_entry.dart` declares the sealed `FeedEntry` with `CardEntry`,
  `SeenEntry` and `ChatEntry`, and `FeedTab` with the rule for which entries a tab takes. The entries
  are values; the old trio was mutable and the screen wrote into it from four places
  (`item.card = card`, `item.error = null`).
- `CardEntry.key` is nullable and `WordCardKey.sourceId` is not. An entry with no key is a card that
  no subtitle source can produce, which is what the entry said before the load that would never
  answer; the repository never has to invent a source id to be asked for a card.
- **Entries are addressed by their place in the list, and the list is append-only.** A card takes
  seconds to arrive, so the entry is posted first and the card written into it afterwards. There is no
  id on the entry because nothing has ever needed to reorder or remove one.
- **That has a trap in it, and it cost an afternoon.** `Cubit.emit` does not publish a state equal to
  the one it holds, so "clear this entry's error" on an entry that has no error publishes nothing —
  and an entry identified by `identical()` is then never the one the reply goes to. `loadCard` is
  numbered the way `SubtitlesCubit` numbers its loads: a counter that moves when the file changes,
  and a reply whose counter has moved on is dropped. `feed_cubit_test.dart` pins both halves,
  including the pair value equality cannot tell apart — a reply for the old file's word, and the new
  file's entry for the same word, are the same value.
- `_postedCards` and `_postedOccurrences` are the cubit's own fields rather than state: neither is
  drawn, and `clear()` throws them away with the file.
- `updateAnswer` finds the entry to write into by asking which one is streaming, so there is nothing to
  keep in step with the chat.

### The panel is the feed feature's widget, and it is where the two cubits meet

- `features/feed/presentation/widgets/` is `feed_panel.dart` (the whole glass panel, its tabs, the
  list and the ask box), `feed_list.dart` (`FeedList` and `FeedActions`), `chat_bubble.dart`,
  `ask_box.dart` and `seen_chip.dart`. `lib/card_view.dart` and `lib/feed.dart` are gone; the card's
  view is `word_card_view.dart` and `card_tag.dart`.
- `FeedPanel` is where the answer is copied into the feed: a `BlocConsumer` over `ChatCubit` writes
  each piece into the entry waiting for it. Neither cubit reads the other, and the panel is the one
  place the two are put together. ARCH-028's note predicted a mirrored `isAsking` in the feed state; it
  was not needed, because the panel can read both and the busy flag is drawn from `ChatCubit`.
- **Asking is the player's, not the panel's.** The box reports the text it holds; the media session,
  the position and the pause are the player's, the same way `SubtitlesCubit`'s methods take `mediaId`
  as a parameter. The panel clears the box only once the question is going through, so a question
  typed while an answer is still coming waits in the box, as it did.
- `focusRequest` is a counter and not a bool, because the ask box may not have been built when the
  request was made — the panel was closed — and asking twice in a row has to focus it twice.
- **The auto-scroll is one line now**: after every redraw the list jumps to its end unless the reader
  is more than `_stickThreshold` px from it. The old `changeFeed` called `setState` and the post-frame
  jump itself, so only the changes it was told about moved the list; the list is not scrollable while
  there is nothing in it, so following every redraw is the same thing and cannot loop.
- The two `Positioned`s — the panel and the collapsed button — stay in the player: they are placed
  against the video with the player's own insets. `FeedPanel` is the whole box, not the layout.
- `PillTabs` moved from `lib/glass.dart` to `core/widgets/glass.dart`. It was left there on the grounds
  that only the player used it, and the panel is what made that untrue; it is a shared pill beside
  `FilterPill` and `ActionPill`, not the player's.
- `FeedActions` is the bundle of what the panel cannot do for itself: replaying a line, saving a card,
  marking a lemma known, asking about a card. The panel is the feed's; the player still holds the
  media.

### What the refactor changed that was not meant to

- A failed chat showed the learner the failure's *type*: the old screen caught an already-mapped
  `Failure` and wrote `'$e'`, which is `Failure.toString()` — `ServerFailure: the sidecar is not
  ready`. The message is what the bubble carries now.
- "The file is still being read" was raised as a `StateError` and stringified the same way, so the
  bubble read `Bad state: The file is still being read; try again in a moment.`. The sentence is what
  it says now.
- The chat's SSE connection was never cancelled: the `await for` ran to the end of the answer even
  after the panel and the route were gone. `ChatCubit.close()` cancels it, and a piece that arrives
  after the panel has gone is dropped.
- A card's "Try again" asks the source the card was made from, not whichever source is selected now.
  The old code took `sub.state.sourceId!` at the moment of the retry, which after switching tracks
  asked a different source for the same line.
- `Analysis.cards` is `List<WordCard>`, so anything that reached into it as a map had to change. That
  is `PlayerScreen.markers` and `prewatch.dart`, and nothing else.

### The words a question is about are two sentences, and only one of them is translated

- **The bug this fixes.** The chip over the ask box was one finished string, `l10n.wordInLine(words,
  line)`, and it was sent to the model as `selection` — which
  `sidecar/services/tutor/tutor_prompt.py` puts in front of the question as `Selected: {selection}`.
  An Arabic learner therefore asked about `Reckless — في «line 3»` and an English one about
  `Reckless — in "line 3"`, from a `tutor.txt` that names the learner's and the film's languages and
  nothing else. Two things were wrong with it: the same question got a different prompt when the
  interface language changed, and the prompt's contents were a test of an ARB file, so no test could
  be written for them.
- **`AskAbout(words, line)` is the fix.** It lives in the chat feature's domain because the thing it
  exists for is a question, and the feed already reads the chat's types (`ChatMessage` in
  `ChatEntry`). It carries the two facts and answers the two sentences:
  - `AskAbout.selection` — `words — in "line"`, always English, owned by the entity the way
    `SubtitleSourceKind.wire` owns the name the sidecar is sent back. This is what goes on the wire.
  - `aboutLabel(l10n, about)` in `features/feed/presentation/feed_labels.dart` — the chip's words and
    the line under the question in the feed, in the interface's language.
- The type of `AskQuestion`'s and `ChatCubit`'s parameter is `AskAbout?`, so a `String` does not
  compile where a prompt is written. That is the guarantee; the rest is belt and braces:
  `FeedState.about` and `ChatEntry.askingAbout` hold the facts and the two widgets word them, so
  there is no longer a rendered sentence anywhere in the state.
- `AskQuestion`'s own test prints the two sentences side by side for an `AskAbout` and fails if they
  are ever the same, and `test/l10n/prompt_copy_test.dart` holds the other half up: `l10n.wordInLine`
  is read in exactly one file, so a second reader — and with it a second sentence somebody could hand
  to the chat — fails the build.
- The chip's wording is still one string for the learner, drawn twice from the same helper: over the
  ask box, and under the question in the feed. That is what `ChatEntry.askingAbout` replaced, and the
  bubble composes it, which is where a `String` used to be glued onto a question text.

## 2026-10-16 · The Material theme stays small: what ARCH-061 asked to add, and why none of it goes in

ARCH-061 ("Move per-widget style overrides into the component themes") asked for three additions and
argued for four omissions. Three steps were struck and two corrected before any of it could be
executed. What survives is this note and `test/core/design/theme_manager_test.dart`.

The issue's own rule — every value moved equals the value at the call site today — is what stopped
each one, and each stopped for the same reason: **one theme field would reach surfaces that need
different answers.**

- **No `sliderTheme`.** There is no `Slider` to theme. `d19a91f` replaced the volume `Slider` with a
  bar because a `Slider` in the pushed player route freezes the accessibility tree for the session
  (flutter/flutter#190357), and `AppSize.sliderThumbRadius` went with the thumb.
  `app/test/glass_test.dart` holds the control bar to building no `Slider`.
- **No `progressIndicatorTheme`.** The eight `LinearProgressIndicator`s want four thicknesses:
  `AppScale.s2` at the card, the review row and the vocabulary row; `AppScale.s3` at the two
  pre-watch bars and the volume bar; `AppScale.s4` at the library hero; and the 4 px default at the
  player's save bar. The issue's gate waited for "exactly one bar", which held when it was written and
  does not now — `linearMinHeight: 2.0` would have flattened five of the eight.
- **No `dialogTheme`.** This was the one addition still on the table, and it is why this note exists.
  In Flutter 3.47 `Dialog` and `AlertDialog` share `dialogTheme.backgroundColor`; there is no separate
  `alertDialogTheme` to pin. The app needs them to differ: its three dialogs are a transparent
  `Dialog` wrapping a `GlassPanel`, while its three `AlertDialog`s — notes, known words, export — are
  Material's surface at 62% alpha. Measured with `dialogTheme.backgroundColor` set to transparent,
  those `AlertDialog`s render at alpha 0. So the colour stays on the three call sites, which is where
  the issue wanted it and where it has to stay.
- **No `inputDecorationTheme`.** Four different asks: no border in the ask field, Material's outline
  in the settings and profile fields, `InputDecoration.collapsed` in the library search and the
  vocabulary filter.
- **No `chipTheme` and no `tooltipTheme`.** Nothing to lift. The three chips pass only `label`,
  `selected`, `onSelected` and `onDeleted`; the tooltips pass no style, padding, decoration or
  duration. Either theme would be a hand-copy of Material's dark defaults — a value-change risk with
  no upside.
- **No `dividerTheme`.** The issue claimed the app draws no `Divider`. It draws three:
  `settings_screen.dart:185`, `vocabulary_screen.dart:409` and `:414`. They pass only `height` or only
  `child`, so there is no colour or thickness to lift — but that was checked rather than assumed, and
  the check is what the issue got wrong.
- **Kept:** `popupMenuTheme.color` and `canvasColor`, both `ColorManager.menuSurface`. The menus are
  the one component every surface agrees on.

`test/core/design/theme_manager_test.dart` holds each of these: the two popup colours, that
`dialogTheme.backgroundColor` is still null, an `AlertDialog` rendered against the surface it draws
today, and the chip, tooltip, divider and input themes compared with
`ThemeData(brightness: Brightness.dark)`. Adding any of the five later fails the build instead of
arriving quietly.

The two `OutlinedButton.styleFrom` sites — `prewatch.dart:285` and `player_screen.dart:1187` — write a
style by hand and are left that way on purpose: two call sites that happen to agree are not an
app-wide look, and promoting either would style every button to suit two.

## 2026-10-16 · A wire shape gets a DTO where it is read, not where it is stored

The app had no DTOs: every reader of a sidecar answer indexed the same `Map<String, dynamic>` for
the keys it wanted, at the call site. A key rename or a shape change had no home and no guard — the
reader that wanted `pause_on_unknown` and the reader that wanted `ui_language` agreed only by
happening to spell the same string. The DTOs introduced across the features give each answer one
name, read once, and the guard in `test/core/architecture_test.dart` fails the build when a feature's
`domain/` reaches for the wire again.

The convention, and the boundaries it deliberately does not cross:

- **A DTO lives where its answer is read: the feature's `data/`.** `core/sidecar/wire/` holds only
  the three shapes that produce no feature's value type — `GET /settings` (read by four features and
  two screens), `POST /llm/test`, `POST /media/probe`. A shape that becomes a feature entity belongs
  to that feature, not to core.
- **Only `WordCardDto` is bidirectional.** It is the one thing the app sends back to the sidecar, so
  it carries `toDomain`/`fromDomain`/`toJson` as a mapper. Every other DTO is read-once: `fromJson`
  builds domain values eagerly, and there is no `toJson` to keep in sync with a request nobody
  re-sends.
- **One wire → one entity: expose `toDomain()`.** One wire → several values: expose named fields
  already in domain types. A method with nothing to answer returns `Result<Unit>`.
- **Request bodies stay inline maps at the call site.** Only answers get named types. A DTO for a
  body nobody reads is a thing to keep in sync rather than a fact about the answer.
- **No unread field is hoisted into a DTO.** `MediaSettingsDto` holds the nine keys the app reads;
  the sidecar's defaults run to a dozen more (`timeout_analysis`, `max_parallel_remote`, the
  temperatures). A field nobody reads is a thing to keep in sync, not a fact about the answer.
- **A repository interface takes value types, not raw maps.** `VocabularyRepository.saveCard` now
  takes a `WordCard`; `SubtitleRepository.sourcesFromOpenMedia(Map<String, dynamic>)` was deleted as
  dead code. A raw map crossing the domain seam is the same defect as a `fromJson` on an entity.

`test/core/architecture_test.dart` holds the rule: `lib/features/*/domain/` may not name `fromJson`,
`toJson`, `jsonDecode`, `jsonEncode` or a `Map<String, dynamic>`, and a feature's `data/` layer must
still read the wire so the rule cannot pass for the wrong reason. `dart:convert` is not banned there:
`profiles/domain/known_words.dart` uses `LineSplitter` to split a learner-pasted word list, which is
a domain utility, not the sidecar's wire.

The DTOs are hand-written, not generated. The sidecar's answers are small and the app reads a
minority of their keys; a generator would produce a type for the dozen keys nobody reads, and the
`fromJson` that names the keys the app reads is the fact worth holding.
## 2026-10-16 · The demo job is gone

- `DemoJob`, the `runDemoJob` line it drew and that key in both ARB files leave `lib/player_screen.dart`: the widget was never instantiated, and `GET /demo/progress` has been out of the sidecar since P2-4. ARCH-043 asked for it; the deck and transcription progress events are the check it once was.

## 2026-10-16 · The player's keys are a service over the cubits

All eleven shortcuts were one method of the player screen's state, reaching into its fields and the engine. It moves to
`features/player/presentation/services/keyboard_shortcuts.dart`, which registers itself with `HardwareKeyboard` and takes
itself off again, so the screen no longer has to remember to do either.

- **One key, one call on the cubit that owns what it changes.** Space and A pause or play through `PlaybackCubit` — which
gained `playOrPause()` and `pause()` for the purpose, so the service never names the port — R and S replay a line through
the session cubit, `[` and `]` shift the cues through `SubtitlesCubit`, T through `FeedCubit`, and F and Escape through
`ControlsCubit`. The two keys the service does not own are passed in as callbacks: the pre-watch quiz reads the analysis
the screen holds, and C posts the card for the line being heard through the screen's own line lookup. `onQuizAnswer`
answers whether a card was there to answer, which is what the key's return value becomes.
- **The guards are the ones that were there, in the same order.** A key on its way up is refused, so is a screen whose
route is not current; a focused `EditableText` keeps every key except Escape, which lets it go; only the arrows and the
brackets survive a held key, which is why the `_ when repeat => null` arm still stands where it did in the map.
- **One handler, not a `Shortcuts`/`Actions` tree.** A `HardwareKeyboard` handler runs before the focus tree, so a
focused button cannot swallow Space; `docs/DECISIONS.md` recorded that choice for the player and this changes nothing
about it.
- **Tested by calling it, not by typing.** `test/features/player/presentation/services/keyboard_shortcuts_test.dart`
hands the service synthetic key events and reads the cubits' states: a key going up, a key nothing answers to, a focused
field, a repeat, and one test per key group. The registration is tested for real, through `sendKeyEvent`.

## 2026-10-17 · Every key is named once

`KeyboardShortcuts` had the player's eleven keys as `LogicalKeyboardKey` literals, the review screen had
its own Space, Enter and digits, and a card in the library grid had Enter and Space again. Nothing
stopped two of them from being the same key, and changing a shortcut meant finding every mention of it.

- **`AppKeys` in `core/design/shortcuts_manager.dart` holds them all**, beside the icon catalog and the
  colour palette. Names follow the action — `playPause`, `seekBack`, `reveal`, `openCard` — because that
  is what a screen asks for. Where two screens bind the same key for different reasons it has two names,
  and both point at one private constant, so the key itself is written down once.
- **The player's amounts stay with the service.** `seekStep` and `shiftStepMs` are how far a shortcut
  moves, not which key it is, and the service that moves is where they belong.
- **`test/core/design/shortcuts_manager_test.dart` holds it**, the same way the icon catalog is held: a
  map of every name to the key it promises, a source scan that fails on a `LogicalKeyboardKey.` under
  `lib/` but the manager, and a check that no two player keys are the same, so a binding cannot be
  shadowed by another on the same screen.

## 2026-10-17 · The provider settings are a feature

`lib/settings_screen.dart` was the whole provider-settings feature: a `StatefulWidget` holding eleven
mutable fields, calling `SidecarClient.send` itself for `GET /settings`, `POST /llm/test` and
`PUT /settings`, casting the raw JSON, and re-rendering on every keystroke through a
`TextEditingController` listener. The provider table and the local-host rule sat at the top of that
file as a map and a function, so neither could be reached from a class that did not import
`material.dart`. `lib/settings_screen.dart` is gone and the settings feature holds both halves.

- **`ProviderPreset` and `ProviderSettings` in `features/settings/domain/entities/`.** The enum
  carries the address it fills in and the name the sidecar stores it under, and a name the sidecar
  does not use reads as `custom` rather than as nothing. `isRemoteBaseUrl` and `hostOf` are domain
  functions because the rule is a fact about an address, not about a widget.
- **`SettingsRepository` is the port** (`load`, `save`, `test`), each answering a `Result`.
  `ConnectionTest` is the value for the third. A server that refused to answer is a
  `ConnectionTest` with `ok: false` and not a `Left`, because the sidecar answers 200 for that and
  the dialog shows the reason beside the models; only transport and non-200 answers fail.
- **Two rules are load-bearing and both are tested.** An `api_key` field is sent only when a
  non-empty key was typed: the sidecar stores the key per base URL and treats an empty one as a
  delete, so an untouched key sends no field. A `model` is always sent on the test call, empty when
  only the model's names are wanted, because that is how the two are told apart.
- **`ProviderSettingsCubit`, not a bloc with events.** Nine events were asked for and eight cubits
  already existed; a cubit is what the rest of the app reads. `open` loads and then lists the
  models, and a load that failed says so instead, because there is no address to ask about.
  `save` stores the state, then checks each distinct chosen model and answers false when one will
  not work, which is what keeps the dialog open.
- **The status line is copy, so it is not in the state.** `ProviderTestStatus` says what happened;
  `settings_labels.dart` says what that reads, the same shape `subtitleStatusLine` already has. The
  strings themselves are unchanged and are in both ARB files.
- **The dialog keeps its two text controllers.** A `TextFormField` reads its value once and the
  base URL arrives after the load answers, so the field has to be seeded from the state when the
  cubit changes it. A `BlocConsumer` listener does that, and nothing else in the dialog calls
  `setState`.
- **`LlmTestResultDto` moved from `core/sidecar/wire/` to `features/settings/data/`** as
  `ConnectionTestDto` with a `toDomain()`. It was the one wire shape in core that produced a
  feature's value type, and the convention says such a shape belongs to the feature.
  `MediaSettingsDto` stays: four features and the player read `GET /settings`.
- **The library names the provider through the enum.** Its port, state and header label carried a
  bare preset string and read the settings feature's map for the name; they carry `ProviderPreset`
  now. A preset name the sidecar does not use reads as "Custom" instead of as the raw word, and the
  library no longer imports a root app file for one lookup.
- **The view is layout, and the copy is not copy.** `ConnectionHint` takes an `onCopy` callback;
  the clipboard is written by `copyToClipboard` in the feature's `presentation/services/`, which is
  the only place in the feature that names `flutter/services`. The dialog reads `state.remote` and
  `state.remoteHost` rather than calling `isRemoteBaseUrl` itself, so the screen is not the only
  place with an answer to whether the provider is local.
- **`isExpanded` on both model pickers.** Material draws an unfocused input hint larger than the
  field's label, so the "Test the connection to list models" hint needed about 549 px in a field the
  560 px dialog leaves 484 px of, and both pickers overflowed the panel on every open. This is not
  new behaviour from the refactor; it is what the pre-refactor dialog did too.
- **Unchanged:** the copy, the tokens, the layout, the privacy notice for a remote host, and the
  save-then-verify sequence. The gear in the player still pauses playback before the dialog opens;
  it no longer needs a `SidecarClient` for it, and its catch-all `debugPrint` is gone because the
  dialog reports its own failures.

## 2026-10-17 · app/lib is down to the three files that belong there

`app/lib/` held ten flat files. Four of them belonged to features and moved; the bootstrap split in
two. What is left is `main.dart`, `app.dart`, `routes_manager.dart` and `app_lifecycle.dart`.

- **The moves are by who reads the value, not by where the code started.**
  `speech.dart` → `features/subtitles/presentation/` because it exists to hand back a
  `SubtitleSource` and its DTO was already in that feature's `data/`. `analysis.dart` →
  `features/word_cards/presentation/` because it holds `WordCard`s and reads `deck_dto.dart` from
  that feature's `data/`. `prewatch.dart` → `features/player/presentation/widgets/pre_watch.dart`.
  `player_screen.dart` → `features/player/presentation/`.
- **`prewatch.dart` was moved whole, not split.** `_SpeechOffer` belongs to subtitles and the quiz
  to word cards, but the widget is a composition of the two that only the player shows, and it
  holds no state. Splitting it is for when something wants the offer without the pre-watch screen.
  It is also renamed `pre_watch.dart`, matching `PreWatch` the way `app_lifecycle.dart` matches
  `AppLifecycle`.
- **`routes_manager.dart` stays because it cannot go anywhere else.** It imports every screen, so
  `core/` may not hold it and no feature owns it. Same reason `app.dart` stays: it reaches the
  library screen, the profile picker and the route generator.
- **`main.dart` is the bootstrap and `app.dart` is the shell** (ARCH-050). `main()` was bringing
  the app up *and* declaring which front door is showing, the locale, and the window's title bar.
  Two jobs, one of which is not the entry point's. Nothing imported `main.dart`, so no caller
  moved. The shell's `dispose` still calls `appShutdown`, and that call is still in the wrong place
  — a widget disposing is not the app shutting down — but moving it is a behaviour change, not a
  move.
- **A sibling at `lib/` root is imported relatively**, a file inside `lib/`'s subtrees by package
  path. `app.dart` reaches `routes_manager.dart` that way; the generated `l10n/` files are the only
  other relative imports left in `lib/`.
- **Why the moves were done before anything else:** `Analysis` and `Speech` are `ChangeNotifier`s
  holding a raw `SidecarClient` and calling `/decks/*`, `/words/status` and `/transcribe*`
  themselves — the last breach of "no screen sends HTTP". Converting them is real work with no
  tests on any of the four files, so the moves went first as four commits that change nothing but
  import paths, and the conversion after. Neither repository covers those calls yet:
  `WordCardRepository` is the single card, `SubtitleRepository` is cues and offset.
- **`PlayerScreen.sidecar` is now used in two places** — `Speech` and `Analysis`. Port those two
  and the field goes, along with `routes_manager.dart` passing `sl<SidecarClient>()`.

## 2026-10-17 · The last two ChangeNotifiers, and the sidecar out of the player

`Analysis` and `Speech` were `ChangeNotifier`s holding a raw `SidecarClient` and calling nine
endpoints between them. They are `DeckCubit` and `TranscriptionCubit` now, and `lib/` has no
`ChangeNotifier` left in it.

- **`POST /words/status` is `DeckRepository.answer(lemma, status)`, not a profiles call.** The
  sidecar routes it to the learner data, but its one caller is a quiz card, and the quiz is the
  word-cards feature's. One port, one feature, no new domain dependency between features.
- **A status that is not in the enum stays absent where absent mattered.** A card the sidecar has
  not answered about has no `WordStatus`, and a deck status event with no status of its own
  leaves `DeckStatusChanged.status` null. Collapsing either into a default would drop a card out
  of the quiz or invent a state the sidecar never sent.
- **`DeckStatus.starting` is the app's own value** before anything has answered, which is why
  there is a "listen before asking for anything" decision at all and why it has no wire name.
- **A re-read after an event is best-effort, a read after a start is not.** `_snapshot` and
  `_refresh` are two methods for that one difference: the deck is already saying what it is doing
  through the stream, so a re-read that fails leaves the list a moment behind, while a failed
  start has to stop the deck and say why.
- **The recognition says it is done by putting the track in its state**, not through an `onDone`
  callback the constructor was given. The player screen listens for it and loads the track. Its
  progress is said under the title beside the subtitles' own status, which is what `Speech` was
  doing with `notifyListeners`.
- **`Speech` took an `AppLocalizations` because a `ChangeNotifier` has no `BuildContext`.** That
  hack is gone: `transcriptionLabel(l10n, state)` sits beside `subtitleStatusLine`, and the
  wording is unchanged.
- **`PlayerScreen.sidecar` is gone.** The screen is handed `DeckRepository` and
  `TranscriptionRepository` like every other port it takes. Every remaining mention of
  `SidecarClient` under `lib/` is a DI module passing one into a `data/` class, or
  `app_lifecycle.dart` closing it at shutdown.
- **Each of the two is made by the screen and thrown away with what it belongs to** — a deck with
  its subtitle source, a transcription with its file — so `_withDeckAndTranscription` gives the
  tree whichever of them exists and builds the listeners that act on them with them.
- **`pre_watch.dart` was left whole.** It reads the two states from context and takes the rest as
  values and callbacks, which is the same shape it had; splitting `_SpeechOffer` out to subtitles
  is still for when something wants it without the pre-watch screen.

## Core folders: design, input, paths

- `core/design/` holds only what is a design value: colour, type, sizes, radii, borders, shadows,
  blur, gradients, icons, motion and the theme. Nothing else in it names a design.
- `AppKeys` moved to `core/input/shortcuts_manager.dart`. It names the keys a screen binds, not a
  look, and its guard test lives in `test/core/input/`.
- `assets_manager.dart` is split in `core/paths/` by what each family locates: `AssetPath` for the
  bundled files, `AppDataPath`, `SidecarPath`, `ThumbnailPath` and `ExportPath`. The shared
  `joinPath` sits in `path_join.dart`. Each caller imports only the family it reads.
- The path guard in `test/core/paths/path_catalog_test.dart` skips `core/paths/` itself, where the
  paths are written, and fails on a bundle path written by hand anywhere else under `lib/`.

## 2026-10-18 · Decks are words only: the expression finder is gone

- Preparing a deck used to ask the LLM for idioms, phrasal verbs and slang, 40 lines at a time. It was the
  slow part of preparing (one model call per chunk before the quiz could finish) and most of what it found
  was not worth a card, so it is removed: `expression_finder.py`, its prompt and schema, and
  `deck_chunks.expressions_found` (migration 0004).
- Prepare is now the word picker alone, with no model call; the quiz is ready once the words are picked.
  Chunks stay: translation still goes chunk by chunk from the playhead.
- `PROMPT_VERSION` is 3, so decks built with expressions are rebuilt without them. Quiz answers live in
  `word_status`, not in the deck, so nothing the learner said is lost.
- Card and vocabulary kinds (`phrasal_verb`, `idiom`, …) stay: a card asked for on demand can still be one.

## 2026-10-18 · An embedded subtitle track is read a window at a time

ffmpeg has to demux a film from its first byte to reach a track inside it, so a 12–18 GB MKV on a hard
disk took minutes to open, twice over (the main line and the second line were read at the same time), and
the app had nothing to show while it happened. `POST /subtitles/load` now starts that read on a background
thread and answers with what has been read so far.

- **The read is windowed**: one minute of the film, then stretches that double, up to five minutes, each
  overlapping the next by five seconds. The first lines are on screen in seconds, and the rest arrive long
  before playback reaches them. Repeated cues in the overlap are kept once by full cue identity, preserving
  distinct lines that start at the same time.
- **The first window is short and the cap is low because `progress` moves once per window.** ffmpeg's
  `-progress` reports nothing at all while `-copyts` keeps the film's own times, so the share read can only
  be published when a window ends. With ten-minute stretches the number sat still for one window at a time —
  27 s on a large remux — which read as a frozen screen. Growing from one minute to a five-minute cap costs
  a few extra ffmpeg starts over the film and keeps the number moving every few seconds: on a 60 fps 4K
  remux the first answer came back before the first poll, the first percent at 2.8 s, the next every 3–11 s,
  and the whole 1 719-line track at 148 s. The 16.5 GB film that the ten-minute windows were measured on
  still finishes in 229.8 s against 229 s, so the shorter windows cost the read nothing. A 2 448-cue track
  read the same way matches one full read cue for cue, with nothing missing and nothing read twice.
- **`ready` says whether the track has been read to its end, `progress` how much of the film is behind the
  reader.** `source_id` is null until the whole track is stored. `since` asks only for the lines after the
  ones already in hand, so a poll stays small.
- **The source is written once, complete, when the read ends.** A half-read track never reaches the database,
  so a later open can never mistake it for a complete one.
- **The app polls every 400 ms.** `selectSource` answers only when the track is complete, so the deck is still
  started on a whole track and its cache key stays honest.
- **The line already on screen stays while another track is read**, until the new one has been read past the
  playhead (`selectSource(at:)`). Switching a track mid-film no longer blanks the screen.
- **The second line is read after the main line, not beside it.** Both read the same file, and a second reader
  halves the speed of the one the learner is reading.
- **The pre-watch screen shows the share read** instead of the "make subtitles from the audio" offer, which
  was answering for a film that had subtitles all along.

## 2026-10-18 — An indexed subtitle track is read whole; windows stay for what the index cannot serve

The windowed read above made a track usable while it arrived, but a full track still cost 148–230 s on the
library's films, because ffmpeg demuxes from the file's first byte. Matroska carries an index of its own,
so a track it can serve no longer waits for ffmpeg at all.

- **`Cues` names every subtitle block's position, so the track is read block by block and the SRT is built
  in the sidecar.** For each cue the index holds the cluster's segment-relative position and the block's
  offset inside it; `services/subtitles/indexed_track.py` seeks straight to each block and reads a 4 KB
  window around it — one I/O per cue, no demux walk over video bytes. Cold reads on the hard disk: the
  16.46 GB film 227.9 s → ~16 s, a 2,462-cue film 92.3 s → ~16 s, Obsession 148 s → ~11 s.
- **All or nothing: the index serves a track whole or not at all.** `read_track` tries
  `read_indexed_track` first and keeps its answer only when it is complete; a single unreachable cue, a
  file that is not Matroska, a codec that is not `subrip`, a compressed track or a file with no cues for
  the stream returns None and the windowed ffmpeg read runs unchanged. A partial fast read never reaches
  the database.
- **`index` is ffmpeg's stream counting, spelled out.** The caller's stream index is the position of the
  track's entry in `Tracks`, which is the order `ffprobe` numbers streams and `Cues` entries agree on —
  checked against `ffprobe`'s stream list on films with 38+ subtitle tracks.
- **The fast read publishes once, at 1.0.** The controller contract is untouched: the whole track arrives
  in one answer, and `preparing` ends within seconds instead of moving percent by percent.
- **Verified cue-for-cue against the ffmpeg readings taken during the diagnosis** (temp baselines, not
  committed), on `(start_ms, end_ms, text)`: Spider-Man track 2 1775/1775, F1 track 2 2462/2462, Obsession
  track 6 1719/1719 — the last matching the committed 148 s baseline's count too. `test_indexed_track.py`
  covers the tiny ffmpeg-built fixtures, the refused cases, a cue-less Matroska exercising the fallback,
  and that a load never calls ffmpeg for a track the index serves.

## 2026-10-25 · A player key stops before the focus tree

- **The focus tree is handed every key too.** Flutter passes a key to every `HardwareKeyboard` handler and then to the
focus tree, whatever the handlers answered, so the entry of 2026-10-08 was wrong about it: after an arrow seeked, the
app's default shortcuts moved the focus to the nearest button, and Space could press the focused one as well as play.
- **`KeyboardShortcuts.onFocusKey` on a `FocusScope` around the player screen.** The handler keeps the last key it ran,
and the scope answers `handled` for that same event, so the focused widget never sees it; every other key — Tab, Enter
— still reaches it. The scope takes the focus when the screen opens, and a field that lets the focus go hands it back to
the scope, so the focus never sits above it on the route.

## 2026-12-09 · The library's stills are ours, taken by the sidecar

- **The desktop thumbnail cache is gone** (`system_thumbnails.dart`, `ThumbnailPath`). It only ever
  existed on Linux and only for a folder some file manager had browsed, so everywhere else the
  library drew its placeholder glow.
- **`services/media/thumbnail.py` takes one frame per video with ffmpeg**, a tenth of the way in,
  into `thumbnails/` in the app's data directory, named by the hash of the file's path. The library
  read takes them beside the probes; a still newer than its file is kept, one ffmpeg cannot take
  answers `None` and the placeholder stands.
- **The path rides the wire** as `thumbnail`, so the app no longer looks anything up itself.
