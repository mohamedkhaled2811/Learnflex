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
