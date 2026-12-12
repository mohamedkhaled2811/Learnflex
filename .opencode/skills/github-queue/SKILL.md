---
name: github-queue
description: GitHub label queue discipline — ai-factory enqueues, factory:in-progress/done/failed track state, untagged issues are never touched. Use when working from GitHub issues.
---

# GitHub label queue

| Label | Meaning |
| --- | --- |
| `ai-factory` | Queued for the factory (name configurable in `factory.yaml` → `github.label`) |
| `factory:in-progress` | Claimed; watcher ignores it |
| `factory:done` | Finished, summary + PR link in thread |
| `factory:failed` | Finished with failure, reason in thread; remove label to retry |

Rules:

- No `ai-factory` label → the factory does not pick up, comment on, or
  label the issue. It remains a normal human issue. Tagging it later
  enqueues it at the next watcher poll.
- One watcher per repo. It claims by adding `factory:in-progress` + a claim
  comment **before** dispatching `opencode run --agent
  factory-orchestrator`. Claim order matters: never dispatch unclaimed.
- Tagging is consent to work and to open a **draft** PR on a `factory/...`
  branch (when the adapter enables PRs). Never consent to merge.
- Completion labels are set by the orchestrator's final report step, with a
  thread comment containing: contracts, per-layer changes, verify results,
  UX triage summary, residual risks, PR link.
- Use `gh` CLI only (no GitHub MCP server — it bloats every context).
  Shell allowlists in the agents already scope `gh` usage.
