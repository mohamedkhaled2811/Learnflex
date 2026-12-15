# Issue #127 — Chat: ask-the-model uses stale subtitle as context

## Goal (operator words)
Talking directly to the model references an old subtitle, not the latest subtitle shown, so the LLM gets wrong context and gives wrong answers.

## Acceptance criteria (bug-fix doctrine applies)
1. Reproduce first: failing test showing the model-call context references an older subtitle than the currently displayed one at ask time.
2. Root cause from code evidence (file:line), stated in the report.
3. Fix at the right level so stale context cannot recur (ask-time context derives from current displayed cue by construction).
4. Adversarial variants: ask at cue boundary, ask while paused after seeking, ask with no subtitle loaded.
5. Side-effect sweep: chat UI behavior unchanged otherwise.
- Workarounds only with prominent disclosure per doctrine.

## Phases
1. domain — chat ask flow (cubit/usecase context assembly; `presentation/cubit/**` is domain-owned). If root cause is in widget layer, file a cross-boundary request instead of editing it.

## Surfaces (starting points)
- `features/chat/**` (cubit, usecases, repository), subtitle display state consumption.

## Operator ratification (2026-12-14)
Bounded following cues RATIFIED (≤3 cues / ≤15s after anchor): operator wants accurate answers including what is currently on screen (who is speaking now and what they are saying). Data phase implements request 002 with following cues included; sidecar spoiler tests rescoped to the legacy empty-context path.

## Notes
- Fresh worktree: `flutter gen-l10n` in `app/` before tests.
- Builder commits at green slices (named paths, never push).
