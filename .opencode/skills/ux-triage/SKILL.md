---
name: ux-triage
description: Feature-scoped ux-analyzer runs and evidence-based finding triage (CONFIRMED/REJECTED/DEFERRED). Use after UI-touching phases; checker output is advisory until triaged.
---

# UX triage skill

Full rationale: `docs/UX-QA.md` in the factory repo.

- **Scope**: one feature = one ux-analyzer scenario. Run `uxa run-one
  <project.yaml> --scenario <id> --version <v> --persona <p> --policy
  full-list --seed <n>` with output under `.factory/ux/<issue>/`. Validate
  first (`uxa validate --check-env`); estimate cost (`--dry-run`) when
  unsure. Never run the whole benchmark for a feature.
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
