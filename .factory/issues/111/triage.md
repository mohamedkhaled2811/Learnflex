# Pilot triage — ux-analyzer whole-project export (learnflex-analysis4)

Source: `.uxa-output/learnflex-analysis4/.uxa-output/fix-export-20261212-155123`
(164 findings; synthesis invalid/fallback — raw channels judged individually).
This file records the sampled triage that produced issue #111. Full-export
triage of all 164 is out of pilot scope.

## This pilot (CONFIRMED)

- `copy:cp-02a1edbdfa93892c` — "Note" → "Add note". Code-verified:
  `vocab_row.dart` ActionPill label `context.l10n.note` ("Note"/"ملاحظة"),
  siblings are verb phrases ("Play clip", "Mark known"). → issue #111.

## REJECTED (measurement artifacts, evidence in issue #111)

- `screen:target_size:note` 21px — pill height is `AppScale.s34` token;
  screenshot px under display scaling ≠ logical px.
- `redesign:enlarge-icon-tap-targets` 27px — `CtlButton` fixed size is
  `AppSize.controlButton = AppScale.s44`; same scaling artifact
  (44 × ~0.62 ≈ 27, 34 × ~0.62 ≈ 21 — consistent scale factor).
- Screen-geometry criticals sampled (edge-drift on Ask-a-question capture):
  heuristic groups header/control-bar/panel buttons of a floating-glass
  layout over video as "rows"; presumed false positives pending
  screenshot-by-screenshot verification.

## DEFERRED

- `screen:unlabeled_icon:button` ×4 — identify control via reproduction
  capture (element tree at recorded bounds) before fixing. Candidates:
  icon-only Delete pill (tooltip-only), panel toggles.
- `redesign:P03` library card titles single-line truncated (S05E02/S05E03
  indistinguishable) — real, medium effort, own issue + design pass.
- `screen:contrast_sample:resume` 2.88:1 sampled — sampled-heuristic over
  screenshot pixels; verify against token colors (compute ratio from
  `ColorManager` values) before confirming.
- Remaining ~150 findings (copy/geometry/truncation bulk): untouched by
  pilot; triage in batches by channel when scheduled. Truncation findings
  on dialog body text are presumed mostly false positives.

## Lesson for the pack protocol

Device-px size findings must be cross-checked against design tokens
before CONFIRMED. Added to `factory/skills/ux-triage` (screenshot-px trap).
