# Handoff · Subtitle loading: findings, issue and plan

Working note for whoever continues this work (a human or another agent). Last updated 2026-10-18,
after commit `2e83057`. It describes the original problem, everything measured while diagnosing it,
what is already fixed, and the three-step plan the user chose. It is not part of the product
documentation; `docs/SPEC.md` and `docs/DECISIONS.md` remain the record of what the app does and why.

---

## 1. The issue, as reported

Opening a film showed, on the pre-watch screen:

> "Preparing subtitles… 0%" — the 0% did not move for a long time, then subtitles started loading
> relatively slowly, then it said "No model chosen yet. Pick one in Settings." (the user had reset
> the database and had not configured an LLM model).

Three separate things were hiding in that one report:

| Symptom | Cause | Status |
| --- | --- | --- |
| 0% frozen | the sidecar's `progress` could only move when a window of the film finished, and windows were 2 min then 10 min long | **fixed** in `2e83057` (windows now grow 1 min → ×2 → 5-min cap) |
| slow loading | reading an embedded track means walking the whole 16 GB container (see §3) — structural, not a bug | **partially addressed** (first lines in ~3–7 s); root fix is step 2 of the plan |
| "No model chosen yet" | the deck build needs `analysis_model`, empty after a DB reset | **not a bug** — correct behaviour, panel already offers *Open Settings* |

## 2. What is already fixed and committed

| Commit | What it did |
| --- | --- |
| `f25db92` | Windowed background read of an embedded track: `POST /subtitles/load` answers `ready`/`progress`/`since` on a background thread; the app polls every 400 ms and puts lines on screen as they arrive; the source is written to the database only when the whole track is read; the second line is read after the main line; pre-watch shows a progress line instead of the Whisper offer. |
| `fe97204` | The `DECISIONS.md` entry for the above (`## 2026-10-18 · An embedded subtitle track is read a window at a time`). |
| `2e83057` | Window ladder (1 min, doubling, 5-min cap, 5 s overlap) so the percentage moves every 3–11 s instead of every 27 s; `-progress` plumbing removed because ffmpeg reports nothing while `-copyts` is on. |

Current measured behaviour (through the app's own polling loop, real files):

- Obsession (60 fps 4K remux): first answer before the first poll, first percent at 2.8 s, then a new
  percent every 3–11 s, whole 1,719-line track at **148 s**.
- Spider-Man (16.46 GB): 0% for 2.8 s, percent every 3–8 s, whole 1,775-line track at **229.8 s**
  (229 s with the old 10-min windows — the ladder cost the read nothing).
- Re-opening a stored track: 0.03–0.08 s (database read).
- A 2,448-cue track read windowed is cue-for-cue identical to one full ffmpeg extraction.

## 3. Root-cause findings for the slow full read (measured 2026-10-18)

**Why a full track read takes minutes.** The subtitle payload of a film is a few hundred KB of text,
but in Matroska it lives *inside the same clusters as the video*. Proof: for the 4000–4020 s window
of `Spider-Man.Brand.New.Day.2026.web.mkv`, `ffprobe -read_intervals 4000%+20` reports subtitle
packets at byte **7,219,145,507 / 7,237,968,349 / 7,241,630,815** while video packets of the same
window run from **7,221,269,853** onward — interleaved, not grouped. Reaching every cue therefore
means visiting every cluster of the 16,460,409,155-byte file.

Numbers that bound any fix:

| Measurement | Value | Meaning |
| --- | --- | --- |
| ffmpeg walk of the full track | 16.46 GB in 229.8 s ≈ **72 MB/s** | what we pay today |
| raw sequential read on this disk | ~**145 MB/s** | even a perfect reader needs ≥114 s for a full walk |
| random 512-byte read (20 samples, median) | **16 ms** (worst 31 ms) | this is a **spinning disk**; an SSD would be ~0.05 ms |
| ffprobe listing subtitle packet *positions* on MKV | **> 95 s** (timed out) | ffmpeg has no index path for MKV — it walks the container |
| same question on a 21.7 GB MP4 | **8.8 s**, 2,112 packets (pos+size) | MP4's `moov` sample tables *are* an index |
| subtitle-to-video interleaving | see above | only a reader that seeks past video bytes can avoid the walk |
| `mkvextract`, `MP4Box`, `mediainfo` | **not installed** | only ffmpeg/ffprobe 9.0 (gyan full build) on PATH |

Consequences:

- **Truly instant full-track loading is impossible on this drive** — 16 ms × (one hop per subtitle
  block/cluster) ≈ 20–30 s is the floor for an index-driven reader. Instant requires an SSD, or not
  needing the whole track up front (steps 1 and 3 of the plan).
- The only real cold-read win left is **reading only the subtitle bytes** (step 2): an EBML/cluster
  walker for MKV (read cluster/block headers, `seek()` past video payloads) and the `moov` sample
  tables for MP4, falling back to ffmpeg for anything it cannot decode (compression, encryption).

### Measurement pitfalls discovered (do not repeat them)

- **Python on Windows needs `os.O_BINARY`** (or `open(path,'rb')`). Without it, a 0x1A byte in binary
  data looks like EOF: reads return 123 bytes then 0, and a `while total < n: total += read(...)` loop
  spins forever burning CPU. My first timing scripts did exactly this — the "slow disk" they seemed to
  show was a text-mode infinite loop, not the drive. `dd`/`head` read the same file fine.
- A tool timeout does **not** kill the spawned process. Stray scripts kept reading the disk and
  polluted later timings; check with `Get-CimInstance Win32_Process` (write the PowerShell to a file —
  bash mangles `$_` inside double quotes).
- The app's sidecar runs as `main.py --port … --token … --data-dir … --watch-stdin` and exits when its
  stdin closes (i.e. when the app closes). Killing measurement scripts by explicit PID never touches it.
- The OS page cache makes sequential re-reads report GB/s. Quote cold numbers only from real
  end-to-end track reads, not from a second pass.

## 4. The plan the user chose

Asked which fixes to build, the user answered:

> "first you should ask the user to select the subtitle and audio track if there multiple of either,
> then start with index-driven extractor, once we verify that it does run faster then we can unblock
> the screen early"

So: **step 1** pre-watch track pickers → **step 2** index-driven extractor (must be *measured faster
and cue-identical* before it ships) → **step 3** stop gating the screen on the whole track.

---

## 5. Step 1 — pre-watch track pickers (in progress)

### What already exists (surveyed)

- **The in-play menu already picks both** — [tracks_menu.dart](../app/lib/features/player/presentation/widgets/tracks_menu.dart)
  `TracksMenu` lists audio tracks (`player.now.audioTracks`, checked against
  `await player.playingAudioTrackId()`, selected via `unawaited(player.selectAudioTrack(t))`) and
  subtitle sources (`onSource`). Its label helpers are `static` and private: `_label(l10n, PlayerTrack)`
  and `_sourceLabel(SubtitleSource)` — **extract them** to a shared helper so the pre-watch pickers
  print identical labels.
- **The pre-watch panel has no pickers** — [pre_watch.dart](../app/lib/features/player/presentation/widgets/pre_watch.dart)
  `PreWatch` receives callbacks only; it already does `context.watch<SubtitlesCubit>()` so
  `state.sources` / `state.source` are readable, but selecting a track needs `mediaId`, which only the
  screen has → pass an `onSource` callback like every other action.
- **Call site** — [player_screen.dart:709](../app/lib/features/player/presentation/player_screen.dart#L709)
  `PreWatch(cues:, discovering:, onRetrySubtitles:, … )`; the screen holds `player`
  (`VideoPlayerRepository`, line 85), `sub` (SubtitlesCubit), `mediaId`, `playhead`.
- **Default choice** — `PickDefaultSource` picks the default main/native line from the sources; the
  picker must *show* that default, not change it.
- **Audio list source** — `PlaybackSnapshot.audioTracks` (`features/player/domain/entities/playback_snapshot.dart`)
  filled by `media_kit_video_player.dart` (line ~125) from libmpv. **Open question:** is it populated
  before playback starts? Check `MediaKitVideoPlayer.open`; if tracks only appear after the engine
  loads the file, decide whether the picker waits for them (watch the snapshot) or shows nothing yet.
- `/media/open` returns subtitle sources only (no audio list) — audio comes from the player, so no
  sidecar change is needed for this step.

### Files to touch

1. New shared label helper (e.g. `features/player/presentation/widgets/track_labels.dart`) holding the
   two label functions; `TracksMenu` and `PreWatch` both use it.
2. `pre_watch.dart` — new parameters (`player`, `source`/`onSource` or equivalent), a picker section
   shown **only when there is something to choose** (more than one subtitle candidate, or more than one
   audio track). Follow the existing `_SpeechOffer` DropdownButton pattern; every design value comes
   from the managers (`AppScale`, `AppTextStyles`, `AppIcons`, …).
3. `player_screen.dart` — pass `player` and the `onSource` closure
   (`(s) => unawaited(sub.selectSource(s, mediaId: mediaId, at: playhead))`, mirroring `onRetrySubtitles`).
4. l10n — every new user-visible string goes into **both** `app/lib/l10n/app_en.arb` and `app_ar.arb`
   and is read as `context.l10n.key`; `test/l10n/arb_test.dart` enforces parity. Existing keys
   (`audio`, `subtitles`, `off`, `trackLabel`, `audioSubtitles`, …) may be reused.
5. Tests — extend `app/test/features/player/presentation/widgets/pre_watch_test.dart`: picker visible
   with several sources, hidden with one, selection calls `onSource`; audio section similar.

### Rules that apply (from AGENTS.md)

- Design values only from `core/design/*` managers; no magic numbers; no hand-written colours/sizes.
- State is Bloc (`Cubit` + `Equatable` state + `copyWith` + full `props`); only composition root and
  DI reach `sl`.
- Comments say what code *is*, never how/why it was written or which task it belongs to.
- `flutter analyze` and `flutter test` must both be green before finishing.

---

## 6. Step 2 — index-driven extractor (design notes, not started)

**Goal:** cold full-track read from 229 s to ~20–30 s on this HDD (≈1–2 s on an SSD), with output
**cue-for-cue identical** to ffmpeg's.

**Shape.** Add a fast path beside the existing windowed reader, behind the same seam
(`services/subtitles/`): an extractor that returns the whole track in one call, so
`SubtitleController._read` gets all cues immediately, publishes `progress=1.0`, and writes the source
once as before. Keep the windowed ffmpeg path as the **fallback** for anything the fast path refuses.

- **MKV:** a small EBML walker — read the header/SeekHead/Cues, walk clusters, parse each block's
  header (VINT track number, size, timecode, lacing flags), `seek()` past payloads of other tracks and
  read only ours. Must handle lacing (multiple frames per block), header-stripping compression, and
  bail out cleanly (→ ffmpeg) on zlib/encryption/unknown codecs. Estimate ~300–400 lines.
- **MP4:** parse `moov/trak/mdia/minf/stbl` (`stsd`, `stts`, `stsc`, `stsz`, `stco`/`co64`) to get each
  subtitle sample's byte range. **Risk:** MP4 subtitles are usually `tx3g`/mov_text (binary timed text)
  or `wvtt`/`stpp`, not raw SRT — a payload decoder would be needed, or keep MP4 on the ffmpeg path
  for now. Verify which codecs your files actually use before building:
  `ffprobe -select_streams s -show_entries stream=codec_name -of csv <file>`.
- Payloads in MKV for `subrip`/`ass` are raw text → feed straight into the existing
  `parse_subtitles` (ASS stays ASS; subrip passes through).

**Verification protocol (required before step 3):**

1. Unit tests on a tiny MKV/MP4 built by ffmpeg in-test (pattern exists in
   `sidecar/tests/test_subtitle_sources.py`).
2. Cue-for-cue diff against ffmpeg on real files (recreate the deleted `_diff.py` harness: full
   `extract_track` + `parse_subtitles` vs `read_track`, compare `(start_ms, end_ms, text)` lists).
3. **Timing on a cold file, measured end-to-end** through the polling harness (pattern: the deleted
   `_watch_progress.py` — `TestClient(create_app('t', 'sqlite:///<tmp>', tmpdir))`, `Bearer t`, poll
   `POST /subtitles/load` every 400 ms). Compare against the 229.8 s Spider-Man / 148 s Obsession
   baselines. Warm-cache numbers are meaningless — use a film not read recently, or state the caveat.

## 7. Step 3 — unblock the screen early (design notes, do not start before step 2 is verified)

Today `SubtitlesCubit.selectSource` answers only when `ready` (whole track), so the deck — and the
learner's sense that loading finished — waits for the full read. Change: treat the track as
**playable** once the first windows cover the playhead (the cue list is already on screen), let the
screen say "ready" and start watching, and keep the deck start on `ready` (its cache key must stay a
complete track). Touches `subtitles_state.dart` (a `ready`-vs-`preparing` distinction), `pre_watch.dart`
(progress line ends earlier), `player_screen.dart` (`followDeck` timing), plus tests in
`subtitles_cubit_test.dart` and `pre_watch_test.dart`.

---

## 8. Verification commands

```bash
cd app     && flutter analyze && flutter test        # expect clean / 590 tests (green at 2e83057)
cd sidecar && .venv/Scripts/python.exe -m pytest -q  # expect 885 passed, 17 failed
```

The 17 failures are **pre-existing environment drift** in `test_word_picker`, `test_deck_builder`,
`test_vocabulary` (spaCy/wordfreq); they fail identically on `HEAD`. Everything subtitle/media/source/
settings related is green. There is also `uv run pytest` per AGENTS.md; the venv interpreter above is
what has been used in this session.

Git: commits are one logical change each, detailed messages, **never push without asking**; ask the
user whether to commit at the end or as we go (they chose commits at the end so far).

## 9. Environment

- Films under `F:\Media\Movies` (HDD, ~145 MB/s sequential, 16 ms random). Examples: Spider-Man
  16.46 GB / 8,700 s, Obsession 6,543 s, Project Hail Mary 9,382 s, Backrooms MP4 21.7 GB.
- ffmpeg/ffprobe **9.0** (gyan full build) on PATH; **no** mkvtoolnix, MP4Box or mediainfo.
- The app starts its own sidecar (§3); tests build their own app with `server.create_app`.

## 10. Immediate next actions when resuming

1. Read `features/player/data/media_kit_video_player.dart` to confirm when `audioTracks` fills.
2. Extract the label helpers, add the picker section to `PreWatch`, wire it in `player_screen.dart`.
3. Add/extend l10n keys (both languages), extend `pre_watch_test.dart`, run
   `flutter analyze` + `flutter test`.
4. Then step 2 (extractor), with the verification protocol in §6.
