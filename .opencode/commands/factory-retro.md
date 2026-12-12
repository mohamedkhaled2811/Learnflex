---
description: Draft factory self-improvements (AGENTS/skills/agent rules) from accumulated lessons
---

Draft factory improvements from `.factory/lessons/`:

1. Read every lessons file under `.factory/lessons/` and recent
   `.factory/ux/*/triage.md` reports. Group by root cause; count
   occurrences. One occurrence is a note; two or more is a candidate rule.
2. For each candidate, propose the smallest concrete change: an `AGENTS.md`
   line, a skill paragraph, or an agent-prompt sentence — with the lesson
   evidence behind it. No speculative rewrites.
3. Write proposals to `.factory/retro/<date>.md` for human review. Do not
   apply rule changes yourself and do not edit product code in this
   command. Applied rules later land as their own reviewed commit (or
   draft PR), never silently mid-issue.
4. For each adopted rule already in force, note where it proved itself
   (lesson ids) so dead rules can be pruned in a future retro.
