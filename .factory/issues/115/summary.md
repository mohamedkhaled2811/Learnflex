# Issue #115 — summary

Accent contrast fixed at the theme level. Audit-first, orchestrator-approved fix.

## Result

- Fix commit: branch `factory/issue-115-accent-contrast` (hash in PR).
- Verify PASS (2 rounds): analyze clean; full `flutter test` 665 passed, 1 failed =
  pre-existing #113-owned hero test (base predates PR #118). Contrast guard 9/9.
- Evidence: `.factory/evidence/115/before.png` / `after.png` — same dialog/fixtures;
  plain-button labels deep violet → pale lavender, Save black → white on accent,
  segment counts dimmed → full strength. Ahem test-font glyphs; colors comparable.
- Push/PR: draft PR by orchestrator; merge stays human.

## What changed (3 files)

- `theme_manager.dart`: `onPrimary: white`; text/outlined button themes foreground
  `accentSoft`. Fixes all 12 audit group-A and 6 group-B sites at the source.
- `glass_segments.dart`: count Opacity(.7) removed (both states full strength).
- `contrast_guard_test.dart` (new): ≥4.5 luminance asserts for intended pairs +
  theme-seam asserts; imports existing `contrastRatio` (verify Minor corrected
  in round 2: local reimplementation removed).

## Decisions

- Theme-level fix over 17 per-site styles (audit verified no light-fill surfaces;
  worst case menuSurface accentSoft = 8.807:1). Explicit pill/button styles unaffected.
- Graphic accent borders/indicators (<3:1 on glass/menu): follow-up candidate, not here.
- Disabled-state button colors: out of audit scope, untouched.
- Guard scoped to shipped default tokens (design-lab reseats excluded by design).
