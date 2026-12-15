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
- Recording did NOT arrive (`bad recording data URL`) — not viewed, no details inferred from it.
- Acceptance unchanged (all variants above). Correction dispatch pending operator's
  text description of which variant(s) still bleed: A→B open switch, rapid sweep,
  same-file re-hover/seek, or other; and whether frames are frozen or continuing.
- PR #141 labels mirrored to FAIL: `factory:reviewed` + `factory:needs-work`.
