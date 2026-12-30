# UX triage — issue #145, scenario resume-seek-pause

STATUS: **BLOCKED** — the feature UX pack produced no findings because the
persona model call is rejected by the provider. Nothing was triaged; no
correction brief exists.

- Branch / head: `factory/issue-145-player-true-fullscreen-with-mpv-style-id` @ `e98db14`
- Build: `flutter build windows --debug` in `app/` → **succeeded**
  (`app/build/windows/x64/runner/Debug/learnflex.exe`).
- `uxa validate --check-env` → **valid** (project, model env configured).
- Runs attempted (all three produced `invalid_runs`, `findings: []`):

| # | output dir | outcome | reason |
| --- | --- | --- | --- |
| 1 | `.factory/ux/145/run` | `provider-failure` | launched `learnflex.exe` (pid 51024) but no top-level window appeared within 30s |
| 2 | `.factory/ux/145/run2` | `model-failure` | `request rejected` (cognitive model call, 0 tokens) |
| 3 | `.factory/ux/145/run3` | `model-failure` | `request rejected` |

- Reports: `run/report.html`, `run2/report.html`, `run3/report.html` — all with
  an empty `findings` map and `redesign attempt: unavailable; no page captures`.
- Channels produced: walkthrough **none**, page checks **none**, redesign
  **none**, copy **none**. `uxa export` was not run — there is nothing to export.

## Root causes (environmental, not product)

### 1. Worktree dev sidecar venv missing (run 1)

`learnflex.exe` launched but created no window. Running the exe directly:

```
[ERROR:flutter/runtime/dart_vm_initializer.cc(40)] Unhandled Exception:
Could not start sidecar: The system cannot find the file specified
#0 SidecarLauncher.start (package:learnflex/core/sidecar/sidecar_launcher.dart:96:7)
```

`SidecarLauncher._command()` falls back to `<repo root>/sidecar/.venv/Scripts/python.exe`
(`SidecarPath.pythonIn`) when no packaged binary sits beside the exe. The
worktree had no `sidecar/.venv`. Provisioned with `uv sync` in `sidecar/`
(gitignored) — afterwards the exe starts, shows a window titled `learnflex`, the
sidecar answers `GET /library 200`, and single-window capture works. This is a
worktree-provisioning gap, not a #145 defect.

### 2. Cognitive model slug is no longer free (runs 2 and 3)

```
"reason": "model-failure: request rejected"
model: meta/muse-ember-1.1:free, endpoint https://openrouter.ai,
prompt_tokens 0, completion_tokens 0, latency 387–2472 ms
```

Direct probe of the same endpoint/key returns:

```
HTTP 404 {"error":{"message":"This model is unavailable for free.
The paid version is available now - use this slug instead:
meta/muse-ember-1.1","code":404}}
```

The ux-analyzer cognitive model configured for this repo
(`factory.yaml` → `models.default: openrouter/meta/muse-ember-1.1:free`) is
withdrawn from OpenRouter's free tier, so every persona step is rejected and
the run terminates after the first observation. No rerun can pass until the
model config is changed (paid slug with credit, or a different free model).

## Adapter notes for the next attempt

- `benchmarks/learnflex/project.yaml` points at
  `D:/Projects/Learnflex/app/build/.../learnflex.exe` — the **main checkout**
  (main @ `7f36e1b`), not the issue worktree, so it would drive a build without
  #145's changes. This run used a copy at
  `.factory/ux/145/project-wt145.yaml` with only the executable paths pointed
  at the worktree build; `uxa validate --check-env` accepted it.
- Triage findings: **0 CONFIRMED, 0 REJECTED, 0 DEFERRED** — no evidence exists,
  none was invented.

## What a re-run needs

1. A working cognitive model slug in the ux-analyzer project/factory model config.
2. `cd sidecar && uv sync` in the worktree (or a packaged sidecar beside the exe).
3. The executable path above pointed at the worktree build (`.factory/ux/145/project-wt145.yaml`).

Residual risk: issue #145's UI (double-click fullscreen, idle chrome hiding,
title-bar suppression) has **no** UX evidence from this phase — only the
`flutter analyze` / `flutter test` verification from the verify phase.
