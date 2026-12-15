# Issue #139 — UX triage, correction round 2 (commit `2b3d7e6`)

STATUS: DONE (triage deliverable; scenario run itself BLOCKED — see below)
Scenario: none run. No hover-preview scenario exists in
`D:/Projects/ux-analyzer/benchmarks/learnflex/project.yaml` (7 scenarios:
resume-seek-pause, translate-word-save-and-check, review-due-and-grade,
prewatch-quiz-and-watch, search-library-open-skip-quiz, ask-scene-question,
browse-settings-and-profile). `factory.yaml` maps default/player →
`resume-seek-pause`, which resumes/seeks/pauses in the player and never
exercises an A→B card-hover switch; running it would not test this change.
Run id: none (no run dir created). Build: not built by this agent.

## What was / was not run (exact)

- NOT run: `flutter build windows --debug`, `uxa validate --check-env`,
  `uxa run-one`, `uxa report`, `uxa redesign`, `uxa copy`, `uxa export`.
  Reason 1: shell tool refused every invocation (`permission.rejected:
  Permission denied: shell`) — attempted `rtk git …` and
  `rtk uv run uxa validate --help` as probes.
  Reason 2 (independent): no hover scenario in the project above, and its
  executables point at `D:/Projects/Learnflex/app/build/windows/x64/runner/
  Debug/learnflex.exe` (main checkout), not this worktree's build output —
  a run would have tested the wrong binary without `2b3d7e6`.
- Relied on instead (all read directly): round-2 code in
  `hover_preview_frame.dart` (advance gate `notePosition` L131–147, fallback
  L581–591, fade build L691–704), `hover_preview_frame_test.dart`
  (advance/fallback tests L2131–2247, frames-gate test L798–891),
  design tokens (`motion_manager.dart:10`, `sizing_manager.dart:55,73`),
  grid layout (`videos_section.dart:152–191`, `video_card.dart:91–101,
  189–206, 402–409`), operator recording frames
  `20261215090711-frame0..7.jpg` + `pr141-recording-comment.md` (factory
  interface `.state/attachments/`), `.factory/issues/139/plan.md` L36–73,
  requests 004/005. Plan records verify PASS for `2b3d7e6` (743 tests,
  hover suite 30/30) — cited as builder/verify evidence, not re-run here.

Scenario outcome: NOT RUN (no `verified-success` claim made or implied).
Real-engine pixel proof of the advance gate remains an operator sweep item
(see F5/residuals). No product code changed by this triage.

## Evidence notes

- Recording (pre-round-2, 62 s, 8 frames ~9 s apart): library home in a
  small unmaximized window; hero (Michael 2026) playing and changing in
  every frame; Movies/Shows rows below; card snippets visible playing on
  hovered cards (e.g. orange scene on the 2nd Movies card in later
  frames); no yellow/black overflow stripes, no clipped badges. Sparse
  frames cannot isolate a 200 ms fade or a frozen-frame bleed moment —
  consistent with `plan.md` L22–28.
- Screenshot-px trap applied: recording frames are compressed 640 px-wide
  captures; no size claim below is taken from capture pixels. Card/title
  sizes are judged against code tokens only.

## Findings (deduplicated, one decision per check)

### F1 — REJECTED (fallback never black)

`build` (L694–704) stacks the still (`widget.child`) under the video layer
at `AnimatedOpacity(opacity: _ready ? 1 : 0)`. Until readiness lands the
video is fully transparent and the still shows; on error `_failed` removes
the video layer entirely (L695, L625–635) and the still remains. The
no-frames-signal fallback (L581–591) is gated identically: a load/seek
announcement alone never sets `_ready` — it needs an advancing second
position (anchor rule, same as the controller path). Test evidence:
`frames gate the snippet…` asserts opacity 0 + still present with
positions but no frames, and with frames withheld past a 2.6 s stall
(L810–856); error test asserts video removed, still kept (L461–499).
The dark 2nd Movies card in several recording frames is that card's own
dark still/scene (the same card shows its playing snippet in other
frames), not a black fallback rectangle. Nothing in evidence shows a
black frame replacing a still.

### F2a — DEFERRED to 005 (fade vs presented frame)

Readiness is a position-advance proxy (`notePosition` L131–147: first
qualifying position anchors, a later greater position lands readiness),
not a presented-frame edge. If the shared texture still holds the
previous file's last frame when `_ready` flips (L554–569), the 200 ms
fade-in (L698–702) would blend that stale frame over the still until the
new file's first `Render`. This window is exactly requests 004/005's
subject (005 L17–40: `open()` completes pre-presentation; same-size
switches keep the old surface). It is real but not reproducible from the
sparse recording frames, and no presentation-side change can close it —
DEFERRED to the 005 native presented-frame phase. Not a new round-2
defect: round 2 narrowed the window (announcement alone no longer fades
in; tests L2141–2161 assert opacity 0 through frames-signal + load-zero +
start-target announcements).

### F2b — REJECTED (fade duration token)

`AppMotion.quick = 200ms` (`motion_manager.dart:10`) is the design token
for "a fade, a hover, a control arriving" — deliberate, shared with the
card lift (`video_card.dart:76`). The snippet already plays beneath
opacity 0 (`playing: true` at open, L513), so the 200 ms begins only at
readiness and overlaps already-advancing playback; neither a shorter nor
longer token is evidenced as better, and lengthening would widen any
F2a blend. No frame in the recording shows a stuck or delayed fade.
Residual: perceived delay stack is debounce 350 ms (L10) + open/seek +
one extra position tick (real `time-pos` cadence unknown from here) —
only an operator sweep can judge feel; that is F5's sweep, not a token
finding.

### F3 — REJECTED (small-window grid, no layout impact)

Round 2 is timing-only (`plan.md` L42–45; the `Stack`/`AnimatedOpacity`
structure and all layout code are unchanged). Grid math cannot overflow
horizontally: columns = `((maxWidth + gap) / (tileMin + gap)).floor()
.clamp(1, 99)` with `tileMin = LibrarySize.s280` and per-tile width
derived from the same `maxWidth` (`videos_section.dart:154–160`); title
text is `maxLines: 2`/`1` with ellipsis + full-title `Tooltip`
(`video_card.dart:143–151, 189–206`) — deliberate truncation, not
overflow. At widths below one tile the clamp yields one column whose
tiles shrink under `tileMin`: responsive shrink, no RenderFlex overflow,
and pre-existing (untouched by round 2). Recording frames corroborate:
rows fit, badges (`video_card.dart:404–409`, layered above the snippet)
visible, no overflow artifacts. Capture-px sizes were not used as
evidence (screenshot-px trap).

### F4 — CONFIRMED as doc-debt (not a UX finding, no standalone phase)

Both spots contradict the shipped advance rule:

- L253–256 (seek path): "earns readiness from the first position after
  the seek completes" — the first qualifying position only anchors
  (`notePosition` L138–142); readiness needs a later advancing position
  (L143–146), and pre-completion positions don't count at all (L135).
- L351–354 (`HoverPreviewFrame` doc): "fades in only when frames actually
  arrive (or … on first position)" — for `FramesReadyPlayback` engines
  frames alone never fade in (both halves required, `_syncReady`
  L149–154; `_onFramesChanged` L554–569), and the fallback is
  advance-past-anchor, not first position (L581–591).

User-visible impact: none (comments only). Correction brief (doc-only):
rewrite both comments to the anchor+advance rule already correctly
stated at L122–130, L546–553, L582–584. Bundle into the next UI touch of
this file (the 005 phase rewrites readiness semantics anyway); do not
dispatch a standalone UI phase for two comments.

### F5 — DEFERRED to request 005 (known item, not re-litigated)

Native presented-frame signal / texture clear is pending operator
regeneration of `.opencode/agents/factory-ui.md` (`plan.md` L63–73).
Until it lands, the UI advance gate (`2b3d7e6`) is the sole protection
and pixel-level proof requires an operator runtime sweep (A→B rapid
sweep, same-file re-hover, cold start). This triage neither confirms the
real-engine bleed is gone nor reopens it as a UI defect.

### F6 — REJECTED (advance gate does not break snippets)

Fake-engine tests drive the full rule: opacity stays 0 through
frames-signal, load-zero, start-target announcement, and stale pre-seek
positions, then 1.0 after advancing positions (L2131–2161 open-switch,
L2170–2214 seek-switch, L2216–2247 no-signal fallback) — 3 of these were
red pre-fix (`plan.md` L42–43). Recording (pre-round-2 build) shows
snippets playing on hover; round-2's only behavioural delta is one extra
position tick before fade-in. Real-engine confirmation rides the F5
sweep; no evidence of stuck-on-still.

### F7 — REJECTED (hero untouched)

Separate engines by construction (hover controller doc L20–26; hero
wired independently in `library_screen.dart:294–305`); integration test
asserts hero opacity/playing untouched through hover, exit, and
resume-card hover (test L1097–1288). Recording: hero scenes change in
all 8 frames while hovers come and go below.

## Correction brief for confirmed items

- UX corrections needing a UI phase: none.
- Doc-debt (F4): two comment rewrites in
  `app/lib/features/library/presentation/widgets/hover_preview_frame.dart`
  (seek-path comment L253–256; `HoverPreviewFrame` class doc L351–354),
  bundled with the 005 UI phase. This paragraph is the brief; no separate
  file needed.
- Deferred (005 phase, already filed): presented-frame signal in vendored
  `media_kit_video` + `framesReady` folding (request 005 "Needed shape"),
  then data step 3, then operator runtime sweep. Blocked until operator
  regenerates `.opencode/agents/factory-ui.md`.

## Residual risks

1. Real-engine bleed after the advance gate is unproven pixel-wise until
   the F5/005 sweep; `time-pos` advance is a proxy, not presentation.
2. Perceived snippet-start latency (350 ms debounce + open/seek + extra
   position tick) unmeasured on the real engine.
3. No uxa scenario covers hover preview; future rounds need a scripted
   hover scenario (or explicit acceptance of code+recording triage) —
   and the benchmark exe path must point at the worktree build.
4. Very narrow windows shrink tiles below `tileMin` by design (F3);
   usability at e.g. 400 logical px was not assessed beyond no-overflow.

## Memory

Recall at phase start: Hindsight pages returned were generic
(architecture/conventions/component map); no page content shaped any
verdict above — decisions rest on code, tests, recording, and tokens.
Triage decisions retained to memory at phase end (one ingest doc).
