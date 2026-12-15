# Issue #139 — Hover snippet briefly shows previous video on card switch

## Symptom (operator words)
Hover video A: snippet plays correctly. Hover video B: card briefly shows a bit of A's snippet from where it stopped, then B's snippet plays.

## Acceptance (bug-fix doctrine)
1. Reproduce first: failing test — switching hover A→B must never present A's frames on B's card.
2. Root cause from code evidence (shared hover engine source-switch path, texture/visibility carry-over).
3. Class-level fix: source switch resets presented content by construction (previous frames cannot show on the new card in any switch path: open, seek-if-loaded, rapid sweep).
4. Adversarial variants: rapid A→B→C sweep; same-file re-hover (seek path); grid↔folder-chip switches; switch while previous snippet still loading (no frames yet); switch away and back.
5. Side-effect sweep: hero untouched during hover, frames gate (never black — still fallback), cold-start prepare, exactly-once disposal, debounce, cursor, duration placement.

## Phases
1. ui — hover preview engine/frame + tests. Impl file `media_kit_hero_preview.dart` (data/) only if root cause lives there — file request or note single-file exception for orchestrator decision.

## Notes
- Fresh worktree: `flutter gen-l10n` in `app/` before tests.
- Builder commits at green slices (named paths, never push).

## Correction round 2 — operator runtime sweep FAIL (2026-12-15)
- Operator reports: bug not fixed; video shows it still happening and further explains it.
- Recording now arrived (62.2s, PR comment + local attachments
  `20261215090711-*` in factory interface `.state/attachments/`): 8 evenly spaced
  frames (~0/9/18/27/36/45/54/62s) all show the library home screen — hero video
  preview playing at top (Michael 2026 scenes change frame to frame), Movies/Shows
  rows below. The bleed is brief, so evenly spaced frames alone do not isolate the
  moment; mic audio has no transcript yet. Dense-frame extraction around hovers +
  audio transcription are part of the reproduction packet.
- Acceptance unchanged (all variants above). Correction phase (ui, owning the hover
  presentation seam) dispatches now: identify failing variant(s) from the recording,
  reproduce with a failing test first, fix at the owning layer; cross-layer needs go
  through `.factory/requests/` (data request if the engine impl must change).
- PR #141 labels mirrored to FAIL: `factory:reviewed` + `factory:needs-work`
  (already applied by prior round).

## Correction round 2 — ui phase outcome (2026-12-15)
- Recording: bleed variant = sequential hovers across different files (open-switch);
  bleed frames are FROZEN (previous file's last frame held in the native texture
  surface), matching operator's "from where it stopped". Audio STT + denser frame
  extraction were unavailable to the builder (shell allowlist denied ffmpeg/whisper);
  finding stands on provided frames + code trace.
- Reproduction: 3 new tests red pre-fix on PR #141 head (`Expected: <0> Actual: <1.0>`
  opacity), green post-fix. Commit `2b3d7e6` (ui only).
- Verify (builder): hover suite 30/30, hero+hover 36/36, `flutter analyze` clean,
  full suite 743 passed.
- Cross-layer request filed: `.factory/requests/004-ui-to-data-presented-frame-signal-139.md`
  — engine-side by-construction guarantee (presented-frame signal through
  `FramesReadyPlayback`, or texture clear on stop/open) behind the ui advance gate.
  Scheduled as incremental data phase before round-2 verify; data agent stays in its
  globs and files a request/reports BLOCKED if the fix needs the vendored native
  output or the presentation-owned interface file.
- Data phase outcome: BLOCKED with evidence (`.factory/requests/005-...md`) — no
  Dart-reachable presented-frame signal or surface-clear exists in media_kit 1.2.6;
  honest fix is vendored native (presented-frame channel signal after
  `MarkTextureFrameAvailable`, or texture-clear method), which sits in
  `app/third_party/**` — owned by NO layer in factory.yaml.
- Routing decision (orchestrator, 2026-12-15): vendored video output is the
  presentation surface → assigned to ui layer in factory.yaml
  (`app/third_party/media_kit_video/**`). UI incremental phase implements request
  005 steps 1–2 (native signal + vendored Dart stream); data then folds it into
  `framesReady` (step 3, separate incremental phase, no interface change).
  Linux/macOS vendored parity: follow-up, out of scope (Windows ANGLE verified).
- UI native phase outcome: BLOCKED-permission (evidence: edit to
  `app/third_party/media_kit_video/windows/video_output.h` denied; nothing applied).
  Root cause: runtime enforcement is `.opencode/agents/factory-ui.md` frontmatter
  permissions, NOT factory.yaml — the agent file was not regenerated after the
  glob amendment, and the orchestrator's own edit allowlist cannot touch
  `.opencode/agents/**`. Needed: operator re-runs adapter init/regeneration so
  factory-ui.md mirrors factory.yaml, then re-dispatch the identical 005 packet
  (implementation trace-ready per builder report: ~6 files, presented-frame signal
  option; texture-clear rejected). Until then the UI advance gate (`2b3d7e6`) is the
  sole protection; native by-construction guarantee = pending follow-up, disclosed
  on PR. Data step 3 remains sequenced after the signal lands.

## Cleanup round 3 — minimality strip (operator approved 2026-12-15: "clean them up")
- Contract frozen: no interface/state/schema change. Bug fix itself confirmed
  by operator runtime sweep on head `edc2e9b`; this round removes only
  audit-flagged redundant mechanisms, keeps everything else.
- Audit verdicts (factory-verify, read-only, prior round): correctness PASS
  (analyze clean, 743/743 tests); minimality FAIL on 2 items:
  1. `a8b5e46` data `await _player.stop()` before open in
     `MediaKitHeroPreviewPlayback.open()` — redundant: media_kit
     `Player.open()` already stops internally. Strongest removal candidate.
  2. `856c470` frames-false carry-clear in hover controller
     (`hover_preview_frame.dart` framesReady listener, clearing
     `_framesReadyPath` when `_readyGeneration == _generation`) +
     its synthetic-fake-only test (`frames signal dropping clears
     same-path carry-over`, `emitNoFrames`) — unreachable in production
     paths per audit trace.
- Required, do NOT touch: `c1c7c5a` generation gate + switch queue +
  retired tokens (advance gate alone regresses rapid A→B→C),
  `856c470` bounded retired tokens, `2b3d7e6` advance gate.
- Phases (sequential, same worktree `D:\Projects\Learnflex-wt-139`,
  branch `factory/issue-139-snippet-switch`):
  1. data — item 1. Owned:
     `app/lib/features/library/data/media_kit_hero_preview.dart`
     (+ its data tests if any assert the stop call). Reuse: existing
     `open()` body minus the stop; no new symbols.
  2. ui — item 2. Owned:
     `app/lib/features/library/presentation/widgets/hover_preview_frame.dart`,
     `app/test/features/library/presentation/hover_preview_frame_test.dart`.
     Remove carry-clear + the synthetic-only test (and `emitNoFrames`
     helper if then unused). Keep all other gates/tests. No new symbols.
  3. factory-verify (read-only) — full verify commands + confirm the two
     removals are the only changes vs `edc2e9b` and required mechanisms intact.
  4. UX: no visual/layout change (timing-logic removal only) — no new
     ux-triage dispatch unless verify finds a visible-behavior change;
     prior triage stands.
- Verify: `flutter analyze` + `flutter test` from `app/` (full suite);
  sidecar pytest N/A (no sidecar files touched).
- Requests 004/005 (native presented-frame guarantee) remain pending/
  optional hardening — out of scope for this round, still blocked on
  `.opencode/agents/factory-ui.md` regeneration. Do not dispatch.
- Unrelated uncommitted change in worktree:
  `.opencode/agents/factory-orchestrator.md` (33 lines deleted) — do not
  stage, commit, or revert it in this round; builders commit named paths only.
- After verify PASS + CI green on new head: PR ready (already), labels →
  `factory:reviewed` + `factory:merge-recommended`; on FAIL →
  `factory:reviewed` + `factory:needs-work`. Operator re-sweep advised
  (open path changes) but merge stays human.

## Cleanup round 3 — outcome (2026-12-15)
- Data `f0c28c6` + ui `c426ec8` landed as planned (62 deletions, 0 additions).
- factory-verify: PASS (A–F; analyze clean; 742/742 tests).
- UX triage round 3: scenario NOT RUN (none exists); CONFIRMED 0 new ·
  REJECTED 3 · DEFERRED 0; no user-visible change. Report:
  `.factory/issues/139/ux-triage-round3.md`.
- Full narrative: `.factory/issues/139/summary.md` round-3 section.
  Requests 004/005 untouched; orchestrator.md worktree change untouched.
- Merge-timing correction: PR #141 merged by operator 10:11:09Z from
  `edc2e9b` (merge `871f099`), before round-3 push. Cleanup commits are
  branch-only; follow-up PR #143 carries them to main. #141 labels removed
  (they described cleanup head). Issue #139 stays open until #143 merges.

## Branch-update round 4 (2026-12-15) — behind main by 8
- PR #143 head `3705bbb`: ready, `factory:reviewed` + `factory:merge-recommended`,
  CI green — but 8 commits behind `origin/main` (PR #141 merge `871f099` +
  issue-140 series). Main-side changes vs merge-base `edc2e9b` are disjoint
  from cleanup files (`library_screen.dart`, `video_card.dart`,
  `videos_section.dart`, new scroll-perf test) — checked by diff before merge.
- Action: merge `origin/main` into branch (orchestrator git op; conflicts, if
  any, abort to owning builders — none expected), push. Merge invalidates
  round-3 verify: strip `factory:reviewed`/`factory:merge-recommended` back
  to `factory:needs-review`, dispatch `factory-verify` on merged head, mirror
  verdict + CI state onto labels. No product-code edits by orchestrator.
- UX: merge introduces no new UI change from this issue; round-3 triage stands.
- Requests 004/005 still blocked (factory-ui.md lacks third_party glob,
  checked 2026-12-15) — unchanged, out of scope, disclosed on PR #143.
- Unstaged `.opencode/agents/factory-orchestrator.md` deletion untouched.

## Branch-update round 4 — outcome (2026-12-15)
- Merged `origin/main` → `9cc8364` (parents `304b537` + `871f099`), pushed.
- factory-verify PASS on merged head: analyze clean, 746/746 tests,
  cleanup files byte-identical to round-3 verified `67a55e1`, required
  mechanisms intact, requests 004/005 untouched.
- CI: PR-trigger run `49518652274` success on `9cc8364` (push-trigger
  duplicate cancelled, same SHA).
- Labels: `factory:reviewed` + `factory:merge-recommended` restored.
  Full narrative: `.factory/issues/139/summary.md` round-4 section.
