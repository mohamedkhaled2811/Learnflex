---
name: hindsight-memory
description: Hindsight long-term memory discipline — recall at phase start, retain decisions at phase end, per-repo bank, never store secrets. Use in every factory phase.
---

# Hindsight memory discipline

Memory backend: Hindsight via the coding-agents OpenCode plugin
(`hindsight_*` tools: search/read pages, recall, reflect, diagnose). One
bank per repo. Full setup and limits: `docs/MEMORY.md` in the factory repo.

- **Phase start**: recall with the issue + your layer (tags
  `project:<repo>`, `layer:ui|domain|data`, `issue:<n>`). Use the
  architecture/conventions pages first. Record in your report which
  memories shaped decisions; "no relevant memory" is a valid finding.
- **Phase end**: retain settled decisions, contract choices, failure root
  causes, and rejected-option reasons — decisions and why, not transcripts.
- **Never retain**: secrets, tokens, passwords, personal data, raw private
  content. When unsure, retain the decision abstractly or not at all.
- **Memory is an index, not the record.** Canonical state: git history,
  `.factory/` artifacts, GitHub thread. If a recalled memory contradicts
  the code or a recorded decision, code/record win — and note the outdated
  memory in your report instead of silently obeying it.
- **If the tools are absent/unreachable** (daemon down, plugin not
  installed): say so in your report (`MEMORY: unavailable`), work from
  `.factory/` + repo docs, and retain nothing. Never block a phase on
  memory being down; never pretend a recall happened.
