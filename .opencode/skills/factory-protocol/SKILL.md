---
name: factory-protocol
description: Phase-based factory dispatch — whole-phase packets, frozen contracts, cross-boundary request files, batched corrections, report contracts. Use in any factory agent session.
---

# Factory protocol

Canonical version: `docs/PROTOCOL.md` in the factory repo. Essentials:

- **Phase = one layer, all its work for the issue, one session.** Never
  spawn per task or per finding. Too-large phase? It should have been two
  phases in the plan.
- **Contracts freeze before builders run**: entities, repository
  interfaces, DTOs/schemas, endpoints, state shapes. Changing one later is
  an orchestrator decision recorded in `.factory/issues/<n>/plan.md`.
- **Phase packet** (spawn message) carries: assignment identity, plan path
  + contract section, owned files, prohibited scope, acceptance criteria,
  verify commands, recalled memories, open requests addressed to the agent,
  report contract. Builders read files themselves; nobody dumps the repo.
- **Thinking boundary**: the orchestrator routes and coordinates; the
  phase agent diagnoses and designs its own fix. Packets state symptom +
  acceptance + constraints — never a prescribed solution (reasoning paid
  twice is reasoning wasted). Exceptions: contracts the issue itself
  specifies.
- **Cross-boundary needs** become `.factory/requests/<seq>-<from>-to-<to>.md`
  (needed shape, why, acceptance test). The orchestrator schedules the
  owner. Edit permissions deny the shortcut anyway.
- **Reuse scan**: every phase report names existing symbols reused and
  justifies anything newly created. Duplicates are failures.
- **Corrections are batched**: one brief per owning agent per round. Any
  edit invalidates the prior verify result.
- **Testing doctrine**: tests assert logic/behavior (function outputs,
  state transitions, user-visible strings/semantics, repository mapping).
  NEVER assert widget presence, ancestry, geometry, or style properties —
  over-fitted tests that break on legitimate redesigns are removed on
  sight (full doctrine in PROTOCOL.md).
- **Commits**: builders commit at green logical slices during their phase
  (one logical change each, independently revertable, named paths only,
  never push); corrections are new commits on top. Orchestrator commits
  `.factory/` artifacts and pushes. Draft PR only; never merge (human),
  never push to base.
- **State on disk**: plan, requests, reports, triage, lessons in
  `.factory/`. Context is expendable; these are not.
- **Calibration**: quantitative claims in reports (counts, durations,
  "nothing changed", ratios) must be verified against a primary source
  (command output, diff, file) before being written down — never from
  memory or estimation.
- **GitHub hygiene**: comment prefixes (`Claimed —`, `Done —`,
  `Closing —`) per PROTOCOL.md; PR review labels mirror verify verdicts
  and are stripped on every correction push.
- **Bug-fix doctrine**: reproduce → root cause → fix at the right level
  (make the bug class impossible if possible) → adversarially try to
  re-reproduce differently → side-effect sweep. Workarounds must be
  disclosed as imperfect with their tradeoffs; never ship a sidestep
  dressed as a fix (full doctrine in PROTOCOL.md).
- **Responsive UI duty**: any UI create/change phase checks touched
  surfaces at small window sizes and fixes overflow regressions (flex /
  scroll / shrink / collapse-behind-reveal / compact layout; never text
  shrink or magic numbers). Overflow at any supported size is a defect.
- **Visual evidence**: UI-touching phases capture same-method/
  same-fixture before/after screenshots into local `.factory/evidence/
  <issue>/` (gitignored PR-review artifacts — NEVER pushed to any
  branch, no evidence branches ever). At PR publication the orchestrator
  uploads them via `scripts/upload-evidence.ps1` and embeds the returned
  user-attachments URLs in the PR body — automated, no drag-drop.
  Non-visual changes say so.
