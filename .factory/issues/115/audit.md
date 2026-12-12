# Issue #115 — contrast audit (ui agent, audit-only step)

Method: ratios computed with the repo's own `contrastRatio()`
(`core/design/lab/lab_palettes.dart`, WCAG luminance) + `alphaBlend` for
glass/fill surfaces; empirical styles verified by pumping
`cinemaGlassTheme()` widgets. Sanity vs planned refs: accent/bg 3.053,
white/accent 6.638, accentSoft/bg 10.069, progress/bg 5.471 — math verified.
Theme print: `primary=#6F25ED onPrimary=#000000 onSurface=#E6E8EF`;
implicit TextButton/OutlinedButton label = accent 14px w500; FilledButton
label = black 14px w500. No direct `color: ColorManager.accent` text site
exists — all failures are implicit via theme (`theme_manager.dart:12`
primary accent, onPrimary left at dark-scheme default black).

## A. FAIL — accent text on dark (2.67–2.84:1), surfaces glass/menu

Try again (`word_card_view.dart:108`, `pre_watch.dart:153,192,244` Skip quiz,
`:197` Open settings, `:310` Cancel), Test connection + Cancel
(`provider_settings_dialog.dart:147,154`), Cancel (`known_words_dialog.dart:125`),
Resume (`resume_prompt.dart:33`), Keep watching (`playback_error_view.dart:89`),
Make subtitles OutlinedButton (`pre_watch.dart:319`).
Proposed: accentSoft → 9.297 (glass) / 8.807 (menu).

## B. FAIL — dark text on accent fill (black/accent 3.163; onWhite/accent 2.816)

Save (`provider_settings_dialog.dart:159`), Start watching (`pre_watch.dart:249`),
Know it (`pre_watch.dart:410`), Mark known (`known_words_dialog.dart:129`),
Open video (`video_stage.dart:46`), Open another file (`playback_error_view.dart:94`).
Proposed: white text → 6.638. Do NOT use onWhite (2.816, worse).

## C. FAIL — dimmed counts on segmented pills (`glass_segments.dart:63-68`)

Selected: white@.7 over accent 3.951. Unselected: muted@.7 over glass 4.431.
Proposed: full-strength text both states → 6.638 / 7.887.

## D/E. PASS (no change)

Explicit white-on-accent pills/buttons (PillButton, ActionPill primary,
FilterPill, GlassSegments label, ContinueTag, CtlButton text-on-accent 5.423),
accentSoft/progress text sites (Eyebrow, subtitle hover, word tag, pre-watch
highlight), dropdown/InputChip labels (#E6E8EF, not accent).

## F. Graphic-only accent (out of scope, flagged)

Borders/indicators/dashes at 2.67–3.05 on glass/menu; `accentFill` token has
zero usages (dead). Follow-up candidate, not this issue.

## Orchestrator decisions (2026-12-12)

1. **Theme-level fix approved** (over 17 per-site styles): `theme_manager.dart`
   gets textButton/outlinedButton foreground accentSoft + onPrimary white.
   Audit verified no light-fill surfaces where accentSoft would fail
   (worst menuSurface 8.807).
2. **Both C states fixed** (selected + unselected counts full strength).
3. **Guard test scoped to shipped default tokens** (not design-lab reseats):
   intended text/background token pairs with luminance asserts.
4. Graphic accent borders/indicators: follow-up issue candidate, not here.
