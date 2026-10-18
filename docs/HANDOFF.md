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

## 5. Step 1 — pre-watch track pickers (**done**)

### Outcome

Done and committed as `364e106` (code + tests) with the findings written up as `df3fb0d`.

- A shared label helper `[track_labels.dart](app/lib/features/player/presentation/widgets/track_labels.dart)`
  holds the two menu label functions; `TracksMenu` and the new pre-watch pickers both use them, so they
  print identical labels.
- The pre-watch screen now has pickers, in a new file
  `[pre_watch_tracks.dart](app/lib/features/player/presentation/widgets/pre_watch_tracks.dart)`:
  a subtitle picker and an audio picker, shown only when there is a choice (≥2 candidates, or ≥2 audio
  tracks). The audio picker reads the engine's track list from `player.state` because the file can finish
  loading after the screen is drawn.
- `[pre_watch.dart](app/lib/features/player/presentation/widgets/pre_watch.dart)` receives `player` and
  `onSource`; `[player_screen.dart](app/lib/features/player/presentation/player_screen.dart)` wires them.
- `[tracks_menu.dart](app/lib/features/player/presentation/widgets/tracks_menu.dart)` uses the shared
  helpers, so its own private `_label` / `_sourceLabel` functions are gone.
- Tests: the picker templates the engine load lazily and posts audio tracks through
  `[fake_video_player.dart](app/test/support/fake_video_player.dart)`; new tests cover
  "several subtitle tracks", "one line + one track of sound", "several audio tracks" and that the
  `{on10n}`-style `signal` overwrite still works.

### Answer to the open question from the plan

Does audio appear before playback starts, i.e. can the picker show the track list on day one?
**Yes, with a caveat.** `MediaKitVideoPlayer.open(Media(path))` is synchronous: the file descriptor is
created and `listen` registration begins ("[`media_kit_video_player.dart`](../app/lib/features/player/data/media_kit_video_player.dart)"),
but the track list comes from the decoder status, not from the open itself.
[`MediaKitVideoPlayer._snapshot()`](app/lib/features/player/data/media_kit_video_player.dart) (line ~117) builds `audioTracks` from `_player.state.tracks.audio`,
so the picker only sees tracks once the player emits a `PlaybackSnapshot` for that file. In the
pre-watch screen that first snapshot is already in flight — `open` was called before `_register` — so the
picker collects it lazily (`StreamBuilder` on `player.state`, initial data `player.now`) and re-polls when
the track list changes. The test in `§5.3` simulates exactly that: the screen is built before the reports
land, and the audio picker appears once they do.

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

### Verification of step 1 (as run)

From the app directory, in this session: `flutter analyze` clean; the pre-watch tests pass via
`flutter test test/features/player/presentation/widgets/pre_watch_test.dart` (10 tests, the three new
pick-test cases among them after switching to bounded pumps because the preparing progress bar leaves
`pumpAndSettle` unresolved). The next turn ran `flutter analyze` and the full `flutter test` and both were
green at commit `364e106`.

---

## 6. Step 2 — index-driven extractor (design notes, not started)

---

## 6. Step 2 — index-driven extractor (design notes, not started)

**Goal:** cold full-track read from 229 s to ~20–30 s on this HDD (≈1–2 s on an SSD), with output
**cue-for-cue identical** to ffmpeg's.

**Shape.** Add a fast path beside the existing windowed reader, behind the same seam
(`services/subtitles/`): an extractor that returns the whole track in one call, so
`SubtitleController._read` gets all cues immediately, publishes `progress=1.0`, and writes the source
once as before. Keep the windowed ffmpeg path as the **fallback** for anything the fast path refuses.

### Codec profile of the library (measured 2026-10-18)

Determined from `ffprobe` on every film under `F:\Media\Movies` that is an MKV or MP4:

| File | Format | Subtitle codecs present |
| --- | --- | --- |
| `Spider-Man.Brand.New.Day.2026.web.mkv` (16.46 GB, 38 subs, classic remux, packaged with episode shorter than main movie) | MKV | `subrip` only |
| `Toy.Story.5.2026.2160p.WEB-DL.DV.HDR10+[Ben The Men].mp4` (21.7 GB, 25 subs) | MP4 | `mov_text` only |
| Every other MKV in the library (F1, Project Hail Mary, Obsession, Bugonia, Send Help, …; 8–42 subs each) | MKV | `subrip` and/or `hdmv_pgs_subtitle` |
| Backrooms MP4 (21.7 GB, 3 subs) | MP4 | `mov_text` only |

### What to build, strictly from that profile

- **MKV — `subrip` only today.** Every MKV subtitle that this codebase can actually parse is raw SRT inside
  Matroska blocks: `fetch` reads the MKV for the block's byte offset and size and `SeekHead` of the
  `Cues` element for the file to find them. Blocks are raw text (`subrip` codec); feed the bytes straight
  into the existing `parse_subtitles` (ASS stays ASS; subrip passes through). This is the only realistic
  win on a cold HDD because the files are big (16–30 GB) and the walk costs minutes today.
- **MP4 — `mov_text`**: if you want an MP4 fast path too, first check which codecs your MP4 subtitles are
  actually measured to be: `ffprobe -select_streams s -show_entries stream=codec_name -of csv <file>`. The
  plan already noted that MP4 subtitles are usually `tx3g`/mov_text — binary timed text — not raw SRT.
  Parsing them means implementing the `tx3g`/`stsd`+`stts`/`stsc`/`stsz`/`stco`/`co64` decode pipeline,
  which is real work for a track format the library already reads perfectly with ffmpeg. My advice for an
  earlier step is to **leave MP4 on the ffmpeg path for now** and only build the MP4 index reader if:
  (a) you confirm a structurally fast path is not available without a separate `mp4box`/telemetry transport
  or (b) the slowness shows up on MP4 too in the real end-to-end timing (it should not: ffprobe already
  enumerates those positions from `moov` in 8.8 s on a 21.7 GB file).
- **Pag** `hdmv_pgs_subtitle` tracks are image-first — they are in the menu already and nothing in this
  codebase reads their text; they stay on the ffmpeg path by default.
- **Output shape** — one call that returns every cue of a track. `SubtitleController._read` treats the
  result the same as any other call: publish `progress=1.0` once, then write *the complete track* to the
  database as before. Do not tee the fast path into the windowed poll loop — that puts partial progress in
  the UI, which is the opposite of "/subtitles/load answered as it is read" and is exactly what landed us in
  the slow-loading-perception problem we are fixing here.

### Before writing it: the verification bar

The extractor is only merged when it is **both faster and cue-identical** on real files, against the
already-committed baselines (`2e83057` + the handoff file `df3fb0d`):

1. **Cue-for-cue** against a full ffmpeg read on at least one MKV that the library has. Recreate the
   deleted harness as `sidecar/_diff.py` (or similar, inside `sidecar/` and gitignored): full
   `extract_track(..., codec) + parse_subtitles(...)` vs the fast path on `(start_ms, end_ms, text)`. The
   handoff file `df3fb0d` records that 1,719-line track is cue-for-cue identical to one full ffmpeg
   extraction — do not regress that.
2. **Cold end-to-end timing** through the app's own polling loop, before and after the change, on a film
   not recently read (page cache numbers are lies). Baseline numbers recorded in `df3fb0d`: Spider-Man
   16.46 GB full track 229.8 s (0–2.8 s per percent), Obsession 6,543 s track 148 s. The target for the
   cold MKV read is whatever the index-driven approach actually achieves — the plan's "~20–30 s on this HDD"
   was a floor estimate (16 ms random hop × one hop per subtitle block), not a promise; report the real
   number and run it twice.
3. **Unit tests on tiny files** built by ffmpeg in-test, matching the pattern in
   `sidecar/tests/test_subtitle_sources.py` (small MKV/MP4 aimed to elicit the exact track, with at least
   one cue of text the fast path is expected to return).

The `services/subtitles/embedded_track.py` reader is the centre of this: today it owns
`FIRST_WINDOW_MS = 60_000`, `WINDOW_MS = 5 * 60_000`, `GROWTH = 2`, `OVERLAP_MS = 5_000`, `windows()`
and `read_track()`. A fast `extract_track(video, index, codec, start_ms=0, duration_ms=None)` signature
exists as the ffmpeg wrapper in `services/subtitles/subtitle_extractor.py` today; the decision is whether
the same signature gains a codec/codec-family dispatcher (MKV `subrip` → EBML walker, everything else →
`ffmpeg` fallback) or whether a separate reader module is added and `embedded_track.read_track`
delegates. Either is fine; prefer the smaller diff and keep the `progress` contract truthful.

### Something this plan does not yet know

Whether the one fast path needs to care about the film's stored length at all — today the windowed reader
is given `duration_ms` from `ffprobe`'s `format.duration` (or `None` and reads to the end) and the
`windows()` function turns that into a `(start, length)` ladder. The index-driven reader does not need
`duration_ms` to find tracks — it finds them by the track id and reads their block/entry list — but
`SubtitleController._read` still passes `duration_ms` (or `None`) into `read_track` today. Decide whether
the fast path signature keeps that argument (harmless) or whether the caller becomes responsible for not
asking the fast path for a film whose duration it does not know.

## 7. Step 3 — unblock the screen early (still the last step, after step 2 is verified)

Still the last step, after step 2 is fast and cue-identical on real files. Do not start it before that is
proven — see `§6` verification bar.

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

1. Optionally re-read the same two files above (the audio-track timing question is now answered in §5:
   `open` does sync and the picker live-reads the stream) — this is the file that the next turn was going to
   read anyway, so it is fine to keep on the resume list if the new owner wants to confirm `open` does not
   block the libmpv load.
2. Step 2 (index-driven extractor), with the verification protocol in §6 (not §6 again — do not start step 3
   until step 2 is proven faster and cue-identical on real files). Start there.
3. Re-run the full suite before finishing any commit: `cd app && flutter analyze && flutter test` and
   `cd sidecar && .venv/Scripts/python.exe -m pytest -q`. Commit one logical change at a time; never push
   without asking.
