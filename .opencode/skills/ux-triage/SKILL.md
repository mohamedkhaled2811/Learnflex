---
name: ux-triage
description: Feature-scoped ux-analyzer runs and evidence-based finding triage (CONFIRMED/REJECTED/DEFERRED). Use after UI-touching phases; checker output is advisory until triaged.
---

# UX triage skill

Full rationale: `docs/UX-QA.md` in the factory repo.

- **Scope — the full feature pack, all four channels**: one feature =
  one scenario run, because walkthrough findings, page checks (contrast,
  target size, unlabeled icons, truncation, screen-geometry over run
  frames), redesign ideas (`uxa redesign <run-dir>`), and copy proposals
  (`uxa copy <run-dir>`) all consume the same captures. Procedure:
  build → `uxa validate --check-env` → `uxa run-one ...` →
  `uxa report` → `uxa redesign/copy <run-dir> --max-pages <adapter cap>`
  → `uxa export --all` into `.factory/ux/<issue>/fix-export`. Never run
  the whole benchmark for a feature. Deduplicate page-check repeats
  across frames/steps into one triage decision per check+element.
- **Screenshot-px trap**: size/geometry findings are measured in original
  screenshot pixels. Under display scaling a 44px design-token control
  measures ~27px. Before CONFIRMED on any size/alignment claim, verify
  against the control's token/size in code; contradiction = REJECTED
  with the token cited. Floating-panel UIs also trigger false
  overlap/edge-drift clusters — screenshot check is mandatory there.
- **Never trust the exit code**: `run`/`run-one` exit 0 for valid-but-failed
  samples. Parse `experiment.json` / per-run `result.json` outcomes.
  `verified-success` is the signal; everything else is triage input.
- **Triage every finding against its evidence** (screenshot, UI tree,
  timeline event/metric refs):
  - `CONFIRMED` — reproducible in evidence; write the correction brief.
  - `REJECTED` — disproved by evidence; name what the evidence shows.
  - `DEFERRED` — real but not now; say why and what would change it.
- Write `.factory/ux/<issue>/triage.md` in the format in `docs/UX-QA.md`,
  and retain each decision to memory (see `hindsight-memory` skill).
- Confirmed findings become **one** UI correction phase, then re-run the
  same scenario once. UX findings never block issue completion alone;
  a failed feature-scenario outcome authored for this feature is reported
  as residual risk to the user.
- Desktop targets need an unlocked interactive session and foreground
  focus; if the run cannot start for environmental reasons, report
  `BLOCKED` with the exact reason — do not fabricate findings.
