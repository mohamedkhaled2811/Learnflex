# Issue #139 — UX triage, cleanup round 3 (commits `f0c28c6`, `c426ec8`)

STATUS: DONE (triage deliverable; scenario run itself NOT RUN — see below)

Scenario: none run, no run id. No hover-preview scenario exists:
`factory.yaml` (L96–104) maps default/player → `resume-seek-pause` + six
unrelated flows; `D:/Projects/ux-analyzer/benchmarks/learnflex/project.yaml`
lists exactly 7 scenarios (resume-seek-pause L55,
translate-word-save-and-check L96, review-due-and-grade L137,
prewatch-quiz-and-watch L176, search-library-open-skip-quiz L217,
ask-scene-question L261, browse-settings-and-profile L302), none hovers
cards A→B, and its exe targets the main checkout
(`D:/Projects/Learnflex/...`, L34/L46) not this worktree. Shell also denied
(`permission.rejected` on probes, same as round 2), so no
build/validate/run/report/redesign/copy/export. Scenario outcome: NOT RUN —
no `verified-success` claimed (bug fix itself was operator-sweep-confirmed
on `edc2e9b`, which is operator evidence, not a uxa result).

## Central question: any user-visible behavior change?

**No.** Neither removal changes any production-reachable user-visible
behaviour: fade timing, black/still flash, stuck-still, and hover
responsiveness are all governed by code this diff does not touch. The only
delta is one omitted awaited mpv `stop` round-trip before `open`
(snippet start equal-or-marginally-earlier, direction favourable,
unmeasured) and one unreachable state-clearing statement.

## Findings (round-3 new)

### R3-F1 — REJECTED (removing pre-open `stop()` does not reopen bleed or flash)
`media_kit 1.2.6` native `Player.open()` awaits `stop(open: true)` before
loadlist (pub cache `real.dart` L173–176, read firsthand). The removed call
was a second, redundant stop. Listener-visible stream identical: hover
`framesReady` is `videoParams.map(dw>0 && dh>0).distinct()`
(`media_kit_hero_preview.dart` L38–40). `stop()` never cleared the native
texture (request 005), so it contributed no pixel protection. The round-2
bleed was a fade-timing defect fixed by the advance gate, untouched.
Black-flash axis unchanged. Hero engine listener ignores `false` —
identical before/after.

### R3-F2 — REJECTED (carry-clear removal causes no stuck-still, no stale fade-in)
The removed statement cleared `_framesReadyPath` when `false` arrived while
`_readyGeneration == _generation`. Production cannot produce that state:
open-switch resets generation/`_readyGeneration`/carry before
`engine.open(...)`, so open's internal-stop `false` lands with guard false;
seek-switch never zeroes params (carry survives by design); pause/loop
seeks never zero params; dispose early-returns. Generation-0 corner:
carry still null, clear was a no-op. The removed test needed a synthetic
`emitNoFrames()` emission the real stream cannot produce in that state.
Worst-case hypothetical bounded to same-file re-hover; advance gate intact.

### R3-F3 — REJECTED (fade timing / hover responsiveness changed)
All timing inputs untouched: debounce 350ms, `AppMotion.quick` 200ms,
advance gate, queue, retired tokens. Omission removes one mpv round-trip
from snippet start — equal-or-earlier, not a delay.

## Carried from round 2 — not reopened
- F1 (fallback never black), F2b (fade token), F3 (small-window grid),
  F6 (advance gate does not break snippets), F7 (hero untouched):
  REJECTED in round 2, mechanisms byte-identical here. Stand.
- F2a + F5 DEFERRED to request 005 (presented-frame signal; blocked on
  `.opencode/agents/factory-ui.md` regeneration). Unchanged by this diff.
- F4 CONFIRMED doc-debt (two stale comments: seek-path comment L251–252,
  class doc L347–349), bundled into the 005 UI phase. Still present at
  HEAD; this diff did not touch them. Sole CONFIRMED item overall;
  doc-only, no standalone phase, no user-visible impact.

## Counts
- Round 3 new: CONFIRMED 0 · REJECTED 3 (R3-F1, R3-F2, R3-F3) · DEFERRED 0.
- Carried, unchanged: CONFIRMED 1 doc-debt bundled into 005 (round-2 F4) ·
  DEFERRED 2 to request 005 (F2a, F5) · round-2 REJECTED 5 stand.
- UX corrections needing a UI phase: none.

## Residual risks
1. Real-engine pixel proof rests on operator re-sweep on the new head
   (advised — open path changed; formality per R3-F1).
2. The 005 window (position-advance proxy vs presented frame) is exactly
   as open as round 2 left it; cleanup neither helps nor hurts it.
3. Retained `_readyGeneration = 0` false branch is in the same unreachable
   corner; harmless, noted for a future minimality pass.
4. No uxa hover scenario exists and shell denied, so no four-channel pack
   — acceptable for deletion-only/no-visual-change diff; scenario gap open.
5. Snippet-start latency trim unmeasured on real engine (direction: faster).

## Memory
Hindsight search returned generic architecture/conventions/component-map
pages; no page content shaped any verdict — decisions rest on current code,
media_kit 1.2.6 source, tests, plan/requests, round-2 triage. Round-3
decisions retained to memory at phase end by the triage agent.
