---
description: Run the factory orchestrator on a GitHub issue number
argument-hint: "[issue-number]"
---

Work GitHub issue $ARGUMENTS as the factory orchestrator:

1. Load the `factory-protocol`, `github-queue`, and `hindsight-memory`
   skills; read `factory.yaml` and the repo `AGENTS.md`.
2. Read the issue with `gh issue view $ARGUMENTS`. If it lacks the queue
   label from `factory.yaml` (`github.label`), say so and only proceed if
   the user explicitly overrides.
3. Recall memory for this issue, then write
   `.factory/issues/$ARGUMENTS/plan.md` with frozen contracts and the
   phase list before dispatching any builder.
4. Run phases (domain → data → ui → verify → UX triage if UI touched;
   builders commit at green slices), reconcile `.factory/requests/`,
   batch corrections as new commits, and finish with the issue summary,
   memory retain, and lessons file. Draft PR only if `factory.yaml`
   enables it; never merge.
