# Handoff · Subtitle loading: findings, issue and plan

Working note for whoever continues this work (a human or another agent). Last updated 2026-10-18,
after commit `d7173be`. It describes the original problem, everything measured while diagnosing it,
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
| slow loading | reading an embedded track meant walking the whole 16 GB container (see §3) — structural, not a bug | **fixed** in `00d2107` (index-driven read, §6; the windowed fallback is unchanged) |
| "No model chosen yet" | the deck build needs `analysis_model`, empty after a DB reset | **not a bug** — correct behaviour, panel already offers *Open Settings* |

## 2. What is already fixed and committed

| Commit | What it did |
| --- | --- |
| `f25db92` | Windowed background read of an embedded track: `POST /subtitles/load` answers `ready`/`progress`/`since` on a background thread; the app polls every 400 ms and puts lines on screen as they arrive; the source is written to the database only when the whole track is read; the second line is read after the main line; pre-watch shows a progress line instead of the Whisper offer. |
| `fe97204` | The `DECISIONS.md` entry for the above (`## 2026-10-18 · An embedded subtitle track is read a window at a time`). |
| `2e83057` | Window ladder (1 min, doubling, 5-min cap, 5 s overlap) so the percentage moves every 3–11 s instead of every 27 s; `-progress` plumbing removed because ffmpeg reports nothing while `-copyts` is on. |
| `00d2107` | Index-driven read of an MKV `subrip` track (`Cues` → straight to each block, whole track in one call, whole-track publish at 1.0); windowed ffmpeg read kept as the all-or-nothing fallback. |

Current measured behaviour (through the app's own polling loop, real files):

- Obsession (60 fps 4K remux): first answer before the first poll, first percent at 2.8 s, then a new
  percent every 3–11 s, whole 1,719-line track at **148 s** (windowed baseline, before `00d2107`);
  the index-driven read returns the same track in **~11 s** cold (§6).
- Spider-Man (16.46 GB): 0% for 2.8 s, percent every 3–8 s, whole 1,775-line track at **229.8 s**
  (windowed baseline); index-driven **~13–16 s** cold (§6).
- Re-opening a stored track: 0.03–0.08 s (database read).
- A 2,448-cue track read windowed is cue-for-cue identical to one full ffmpeg extraction; the indexed
  reads are cue-for-cue identical to the ffmpeg baselines on all three films checked (§6).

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

## 6. Step 2 — index-driven extractor (**done**)

Committed as `00d2107` (code + tests); the decision is recorded in `DECISIONS.md`. The plan's verification
bar was run in full — faster and cue-identical on real files — plus one finding the plan did not foresee,
which changed the shape of the fix.

**The finding: `Cues` indexes every subtitle track, so no cluster walking was needed.** The plan assumed the
extractor would walk cluster headers and hop from one subtitle block to the next (floor estimate ~20–30 s:
one random hop per block). Instead Matroska's `Cues` element holds, per cue, the cluster's position and the
block's offset inside it — so the reader seeks straight to each subtitle block, one I/O per cue, and never
walks the file. Measured cold on the HDD: Spider-Man 12.7–16.3 s (vs. 227.9 s windowed), F1 16.1 s
(vs. 92.3 s), Obsession 11.1 s (vs. 148 s).

**What was built** (the plan's own preference: a separate module, smaller diff):

- `sidecar/services/subtitles/indexed_track.py` — `read_indexed_track(video, index, codec) -> bytes | None`:
  parses the segment header, finds `Cues` via the SeekHead (tail scan as fallback), maps ffmpeg's stream
  index to the `Tracks` entry, collects each cue's (time, cluster, relative position, duration), reads a
  4 KB window at each block and builds the SRT bytes. Details learned on real files: `CueTime` is in
  `TimestampScale` ticks (→ ms); block end is `BlockDuration`, else `CueDuration`; a block's timestamp is a
  signed int16, **not** an EBML vint (the first production bug — read as a vint it shifts the text).
- `read_track` tries the fast path first and publishes the whole track once at `progress = 1.0`; everything
  else — not Matroska, non-`subrip` codec, compressed track, no cues, any single unreachable cue — returns
  None and the windowed ffmpeg path runs unchanged. Acceptance is all-or-nothing, so a mixed file can never
  yield a partial fast read.
- `sidecar/tests/test_indexed_track.py` — ffmpeg-built tiny fixtures (a track read whole, per-stream text),
  the refused cases (not-Matroska, wrong codec, video stream, missing stream), a hand-built minimal
  Matroska with no `Cues` exercising the real fallback, and tests that both `read_track` and
  `/subtitles/load` never call ffmpeg when the index serves.

**Cue-for-cue verification** (fast SRT parsed with `parse_subtitles` vs the ffmpeg-extracted references
from the diagnosis session, compared on `(start_ms, end_ms, text)`):

| Film | ffmpeg stream | Cues | Identical |
| --- | --- | --- | --- |
| Spider-Man (16.46 GB) | 2 (English, title "British"; stream 3 is a *different* English track — 97 cues in, "Mum" vs "Mom," — do not compare across them) | 1775 | yes |
| F1 | 2 | 2462 | yes |
| Obsession | 6 | 1719 | yes (equals the committed 148 s baseline count) |

**Known caveats for later:** Obsession's tracks 11 and 13 are near-empty (6 and 4 cues) — sparse tracks,
not bugs, and the index serves them fine; ffprobe's stream order equals `Tracks` entry order on all three
files; a file where some cues lack `CueRelativePosition` falls back whole (none found in the library).

## 7. Step 3 — unblock the screen early (**done**)

Committed as `d7173be` (code + tests). Shape that landed, which was smaller than the estimate above:

- **The status turns loaded the moment the read passes the playhead.** In `selectSource`'s not-ready
  branch, once `_readPast(cues, at)` is true, the status is `SubtitleLinesLoaded(count)` — cues on screen —
  instead of `SubtitlePreparing(progress)`; the read itself runs on to the end unchanged. `selectSource`
  still answers only when the whole track has been read, so `followDeck` still builds the deck on the
  complete track only (its gate is `loaded.sourceId`, which is still set only at ready).
- **No new state type was needed.** `subtitles_state.dart` was expected to gain a ready-vs-preparing
  distinction, but a grep showed nothing besides the pre-watch screen reads `SubtitlePreparing` vs
  `SubtitleLinesLoaded`, and it only asks "is it preparing" — so the existing two statuses already carry
  the distinction. `pre_watch.dart` changed by a comment only: its progress line keys off
  `status is SubtitlePreparing`, which is now false from the playhead on.
- **Switching tracks mid-film is unchanged:** the old line stays and the share shows until the new track
  has been read past the playhead.
- Tests: the cubit suite pins the status sequence (`Loading → LinesLoaded` at the playhead, not
  `Preparing`; and for a mid-film switch `Loading → Preparing → LinesLoaded`), and the pre-watch suite
  pins the screen (share only while the lines have not reached the playhead; no progress line, no Whisper
  offer, after they have). `flutter analyze` clean; full `flutter test` 594 passed at `d7173be`.

---

## 8. Verification commands

```bash
cd app     && flutter analyze && flutter test        # expect clean / 594 tests (green at d7173be)
cd sidecar && .venv/Scripts/python.exe -m pytest -q  # expect 892 passed, 17 failed
```

The 17 failures are **pre-existing environment drift** in `test_word_picker`, `test_deck_builder`,
`test_vocabulary` (spaCy/wordfreq); they fail identically on `HEAD`. Everything subtitle/media/source/
settings related is green. There is also `uv run pytest` per AGENTS.md; the venv interpreter above is
what has been used in this session.

Git: commits are one logical change each, detailed messages, **never push without asking**; ask the
user whether to commit at the end or as we go (this session chose as we go).

## 9. Environment

- Films under `F:\Media\Movies` (HDD, ~145 MB/s sequential, 16 ms random). Examples: Spider-Man
  16.46 GB / 8,700 s, Obsession 6,543 s, Project Hail Mary 9,382 s, Backrooms MP4 21.7 GB.
- ffmpeg/ffprobe **9.0** (gyan full build) on PATH; **no** mkvtoolnix, MP4Box or mediainfo.
- The app starts its own sidecar (§3); tests build their own app with `server.create_app`.

## 10. Immediate next actions when resuming

1. The three-step plan is done and committed: `§5` (pickers, `364e106`), `§6` (index-driven read,
   `00d2107`), `§7` (screen unblocked, `d7173be`). What is left is optional, not a pending step: the
   MP4 `mov_text` fast path was never needed for speed (mp4 `moov` enumeration on a 21.7 GB file took
   8.8 s), so MP4s stay on the windowed ffmpeg read.
2. Before finishing any future change: `cd app && flutter analyze && flutter test` and
   `cd sidecar && .venv/Scripts/python.exe -m pytest -q`. Commit one logical change at a time; never
   push without asking.
