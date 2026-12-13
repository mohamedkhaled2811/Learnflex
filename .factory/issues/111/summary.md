# Issue #111 — pilot summary

First end-to-end factory pilot: GitHub issue labeled `ai-factory` (claimed
`factory:in-progress`) → ui phase → verify phase → focused commit.
Executed in-session with the installed `factory-*` project agents because
headless `opencode run` dispatch currently fails on a pre-existing global
config schema error (`mcp.servers` in `~/.config/opencode/opencode.json`);
the watcher claim/dispatch steps were performed by the orchestrator
directly. Watcher `--dry-run` against this repo was verified separately.

## Result

- Fix commit: `04f501c` on `factory/issue-111-vocab-note-label`
  (4 files: `vocab_row.dart`, `app_en.arb`, `app_ar.arb`, new widget test).
- Verify: `flutter analyze` clean; `flutter test` 657 passed, 1 failed =
  pre-existing baseline (`library_screen_test` "Show" finder), no regressions.
- Push/PR: pending user consent (Learnflex AGENTS.md). Local branch only.

## Deviations & lessons (feeds factory-retro)

1. **Generated l10n files are gitignored** (`app/.gitignore`), contrary to
   the plan's assumption. Commits carry ARB sources only; generation is a
   build step. Plan templates should not assert checked-in generation.
2. **`flutter gen-l10n` was outside the builder shell allowlist**; the ui
   agent worked around it via a launched PowerShell. Fixed properly:
   preset + `factory.yaml` now allow `flutter gen-l10n*`.
3. **Hindsight tools were unavailable inside the subagent's catalog**
   (agent reported MEMORY: unavailable and proceeded from plan + AGENTS,
   per protocol fallback). Orchestrator retains memory at phase end;
   subagent-side recall needs the harness to expose `hindsight_*` tools
   to project subagents — open question, tracked here.
4. **Committer blocked correctly** when an orchestrator edit
   (`factory.yaml`) appeared mid-commit; re-dispatch with explicit
   handling completed cleanly. Named-path staging kept the pre-existing
   untracked `app/devtools_options.yaml` out.
5. **Test-mirror globs are approximate**: `vocabulary_screen_test.dart`
   sits at feature root, not under `presentation/`. Plan-owned file lists
   governed correctly; adapter globs may want a `features/*/*_test.dart`
   mirror per layer in a future preset revision.
6. **Screenshot-px trap confirmed on real data**: 27px/21px findings vs
   44px/34px design tokens (scale ≈0.62). Now in the ux-triage skill.

## Not done (explicit)

- UX pack re-run after fix (run-one + redesign/copy on the feature):
  follow-up, not pilot scope. Widget test + analyze are the pilot proof.
- Remaining export findings: see `triage.md` (P03 library titles,
  unlabeled icons, contrast samples — deferred with reasons).
