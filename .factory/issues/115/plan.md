# Issue #115 — plan (accent contrast)

Computed from `ColorManager` tokens: accent `#6F25ED` text on dark = 2.7–3.1:1;
dark `#111218` text on accent ≈ 3.0:1. AA normal text needs 4.5:1.
Passing tokens: accentSoft `#C6A9F8` 10.07:1 on bg, progress `#9B68F3` 5.47:1,
white on accent 6.64:1.

## Phases (orchestrator gate between audit and fix)

1. **Audit (ui agent, report-only first)**: list every usage of
   `ColorManager.accent` as foreground/text and every dark-text-on-accent-fill
   button, with element, font size/weight, computed ratio (use
   `Color.computeLuminance()` in a test or script — show your math), proposed
   token, proposed ratio. Large-text (≥18.66px or 14pt bold) usages ≥3.0:1 may
   be proposed unchanged with justification.
2. **Orchestrator review** of the audit table (token swaps only;
   no layout/copy/behavior changes allowed in this issue).
3. **Fix (ui agent)**: apply approved swaps; add contrast guard test in
   `app/test/core/design/` computing luminance ratios for intended
   text/background token pairs (accentSoft/bg, progress/bg, white/accent,
   muted/bg, text/bg, etc.).
4. **verify + commit**.
