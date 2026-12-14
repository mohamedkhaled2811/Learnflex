# Triage — ux-analyzer learnflex-analysis4 fix-export (2026-12-12, 164 findings)

Re-checked 2026-12-14 against current main + shipped issues. Report is
AI-generated (synthesis invalid/fallback, model-estimate redesigns/copy);
every class below was spot-verified against issue files and/or tokens.
Prior sampled triage: `.factory/issues/111/triage.md`.

## Already done since the report

- `redesign:P03` library titles (single-line 104px cards) → #116/PR #120: ~4 wider
  cards + More, two-tier titles below thumbnails.
- `redesign:P-05` duration badges / watched cues → #116: uniform duration pill
  inside frame; progress hairline + ContinueMark retained.
- `redesign:P04` lone large card vs folder pattern → #116 unified card treatment
  for loose grid and folder chips.
- `redesign:P07` headings → #117 semantics headings (library/vocabulary/review).
- `copy:cp-02a1edbd…` "Note" → #111 "Add note".
- `screen:contrast_sample:*` (text, ~32) → #115 theme-level fix (accentSoft text
  buttons, white onPrimary, full-strength segmented counts) — implemented in
  PR #121, **not yet merged** (branch conflicting vs current main; rebase owed).
- `screen:unlabeled_icon` ActionPill + timeline slider names → #114 (two of the
  four sampled controls).

## Still valid — worth doing

1. `redesign:P05` (high) — In progress row between hero and folders gathering all
   resumable videos. Real gap verified in issue file; not implemented. Medium
   effort; file as its own issue when prioritized.
2. Graphic (non-text) accent contrast < 3:1 — explicitly out of #115 scope;
   verify against `ColorManager` tokens before confirming any specific surface.
3. `redesign:feed-panel-zones` kernel — empty Feed panel is a blank void with no
   cue where cards/answers land. Styling proposal is subjective; the empty-state
   guidance gap is real. Small polish candidate.

## Unverified — needs reproduction capture before any fix

- `screen:unlabeled_icon:button` ×4 — sampled file: a 60×39px (capture px) button
  in the pre-watch scenario, 7 occurrences, identity unknown (player chrome?
  window buttons?). Do not fix blind; capture element tree at bounds first.

## False positives / measurement artifacts (bulk of the report)

- All `screen-geometry:*` criticals + mediums (~21: edge-drift, sibling-overlap,
  erratic gaps, card-bottom-drift, flush-top) — heuristic grouping of floating
  glass panels over video into fake "rows"; sampled file confirms nonsense row
  edges (53/288/80px). Presumed FP class (per #111 triage sampling).
- `copy:*` ×~49 — UIA text concatenation artifacts (sampled: "Profile: Me.
  Profile: Me" = label + tooltip merged). Not shipped strings.
- `screen:possible_truncation:*` ×~35 — dialog body text + pre-#116 card titles;
  dialog text does not truncate in-app; card-title cases superseded by #116.
- `screen:target_size:note`, `redesign:enlarge-icon-tap-targets`, and the
  size claims inside `redesign:P01`, `redesign:card-action-hit-targets`,
  `redesign:learnflex-prewatch-01`, `redesign:learnflex-01` — screenshot-px trap:
  capture px ≈ 0.62 × logical px on this display (44px token measured 27px,
  34px token measured 21px). Controls meet their design tokens; "44px" demands
  are inflated ~1.6×. Compact density is deliberate desktop design.
- `screen-geometry:visual-hierarchy.uniform-block` ×4 — heuristic over list rows.

## Deliberate design / operator taste calls (not defects)

- `redesign:relocate-resume-to-transport` — resume pill placement (report itself
  flags deliberate-choice pattern).
- `redesign:reserve-purple-for-review-due` — solid purple also marks Play clip
  buttons deliberately (learned playable affordance).
- `redesign:P08` hero block strengthening — full-bleed hero is the design.
- `redesign:label-header-navigation` — icon-only header deliberately preserves
  filename width.
- `redesign:learnflex-prewatch-02`, `redesign:card-internal-spacing-rhythm` —
  grouping/spacing polish proposals, model-estimate only.
- 44px minimum targets generally (see px-trap above; WCAG 2.5.8 AA floor is
  24px, targets already exceed it logically).

## Bottom line

Of ~164 findings: ~50 addressed by shipped issues, ~90 are artifact classes,
~12 are deliberate-design/subjective proposals, and **3 items remain worth
doing** (P05 in-progress row, graphic-accent contrast follow-up after #121
merges, feed empty-state guidance) plus 1 unverified identity hunt
(unlabeled icons). No action warranted on the rest.
