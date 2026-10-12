# LLM Request Tracing Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add an app-controlled, disabled-by-default local trace log for every LLM request, including exact prompts, model outputs, retries, timing, and failures.

**Architecture:** The Python sidecar owns an injected trace-sink interface and rotating JSONL file implementation because it constructs prompts and receives model outputs. Flutter exposes a Bloc-backed setting that uses a GetIt-registered repository and the authenticated `SidecarClient` to enable or disable tracing in the running sidecar.

**Tech Stack:** Python 3.11+, FastAPI, httpx2, SQLite; Flutter/Dart, flutter_bloc, GetIt, existing SidecarClient.

## Global Constraints

- Tracing defaults to disabled on first run and can be toggled at runtime in provider settings.
- Trace files live under the existing app-support data directory at `logs/llm-trace.log`.
- Use JSONL rotation at 10 MiB with three backups.
- Record exact request payloads and model output; never record API keys, authorization headers, or URL credentials.
- Trace file I/O failures must not fail, delay, or cancel LLM requests.
- Full prompts and outputs stay out of the debug console.
- Preserve existing request and response behavior when tracing is disabled or enabled.
- Keep all existing staged and uncommitted work outside this feature unchanged.

---

### Task 1: Define the sidecar trace sink and file writer

**Files:**
- Create: `sidecar/llm_trace.py`
- Create: `sidecar/tests/test_llm_trace.py`

**Interfaces:**
- Produces `LLMTraceSink.emit(event: dict)`, `set_enabled(enabled: bool)`, `enabled`, and `path`.
- `NullLLMTraceSink` is the default disabled implementation.
- `JsonlLLMTraceSink` writes one JSON object per line, safely rotates files, and serializes concurrent writes away from the request event loop.

- [x] Write tests for disabled writes, enabled JSONL records, concurrent record integrity, rotation, and write errors.
- [x] Run `uv run pytest tests/test_llm_trace.py -q` from `sidecar/` and confirm the tests fail because the sink does not exist.
- [x] Implement the minimal sink interface and writer to satisfy those behaviors.
- [x] Run the focused tests and confirm they pass.

### Task 2: Trace every LLM request attempt and output

**Files:**
- Modify: `sidecar/llm.py`
- Modify: `sidecar/tests/test_llm.py`

**Interfaces:**
- `LLM(..., trace_sink=...)` accepts the sink through an optional dependency.
- Each operation has a correlation ID; each HTTP attempt has an attempt number and start/finish/failure records.
- Request records include the exact JSON body. Completion records include response status and raw provider response or assembled stream output.

- [x] Add failing tests for JSON request/output capture, HTTP retry attempts sharing an operation ID, JSON-mode/fix-up attempts, streaming output capture, and timeout/error records.
- [x] Run the targeted tests and confirm they fail for missing trace events.
- [x] Instrument `models`, `_send`, `json`, and `stream` without logging request headers or secrets.
- [x] Run `uv run pytest tests/test_llm.py tests/test_llm_trace.py -q` from `sidecar/` and confirm they pass.

### Task 3: Wire the trace sink and persisted sidecar setting

**Files:**
- Modify: `sidecar/settings.py`
- Modify: `sidecar/main.py`
- Modify: `sidecar/tests/test_settings.py`

**Interfaces:**
- Add `llm_trace_enabled: false` to persisted sidecar defaults.
- `create_app` owns the sink for the sidecar lifetime, places its file under `db_path.parent / "logs" / "llm-trace.log"`, and injects it into every LLM created by routes or settings.
- The existing authenticated settings endpoints read/update the trace preference and apply changes immediately; the settings response includes the trace file path.

- [x] Add failing endpoint tests for the default disabled state, immediate enable/disable, persistence across app recreation, and returned file path.
- [x] Run the targeted endpoint tests and confirm they fail for missing setting/sink wiring.
- [x] Inject the sink through `settings.make_llm` and `/llm/test`; apply setting changes to the live sink.
- [x] Run `uv run pytest tests/test_settings.py -q` from `sidecar/` and confirm they pass.

### Task 4: Add the Flutter tracing repository, Bloc, and GetIt wiring

**Files:**
- Create: `app/lib/features/llm_tracing/domain/llm_tracing_repository.dart`
- Create: `app/lib/features/llm_tracing/data/sidecar_llm_tracing_repository.dart`
- Create: `app/lib/features/llm_tracing/presentation/bloc/llm_tracing_bloc.dart`
- Create: `app/test/features/llm_tracing/sidecar_llm_tracing_repository_test.dart`
- Create: `app/test/features/llm_tracing/llm_tracing_bloc_test.dart`
- Modify: `app/lib/core/di/core_di.dart`
- Modify: `app/test/core/di/injection_test.dart`

**Interfaces:**
- The domain repository loads trace state and changes `enabled`, returning enabled state and the local path.
- The SidecarClient adapter talks only to the existing authenticated `/settings` API.
- `LlmTracingBloc` owns load/toggle states and depends on the repository interface.
- GetIt registers the sidecar adapter and a Bloc factory.

- [x] Add failing repository tests for GET and PUT payloads and returned state.
- [x] Add failing Bloc tests for loading, enabling, disabling, and repository failures.
- [x] Run `flutter test test/features/llm_tracing` from `app/` and confirm expected failures.
- [x] Implement the repository, Bloc, and GetIt registrations.
- [x] Run the focused Flutter tests and GetIt registration tests; confirm they pass.

### Task 5: Add the app setting for trace control

**Files:**
- Modify: `app/lib/settings_screen.dart`
- Create or modify: `app/test/features/llm_tracing/llm_tracing_settings_test.dart`

**Interfaces:**
- Provider settings show an LLM request tracing toggle backed by `LlmTracingBloc`.
- Toggle changes apply immediately; the UI shows the local log path only while enabled and reports save failures without changing the displayed saved state.

- [x] Add failing widget tests for disabled initial state, enabling, disabling, and displayed path.
- [x] Run the widget tests and confirm they fail because the setting is absent.
- [x] Add the Bloc-backed control to provider settings without coupling widgets to SidecarClient calls.
- [x] Run the widget tests and confirm they pass.

### Task 6: Verify the integrated trace lifecycle

**Files:**
- Review all feature files created or changed above.

- [x] Run `uv run pytest` from `sidecar/` (873 passed; two failures were in the existing `test_media` rotation-metadata and `test_sources` path-separator checks, outside the tracing changes).
- [x] Run `flutter test` and `flutter analyze` from `app/`; both passed.
- [x] Inspect generated JSONL records through sidecar tests for prompt/output, timestamps, operation/attempt IDs, and credential exclusion.
- [x] Review the final diff and confirm unrelated staged or unstaged changes are preserved.

## Self-review

- Spec coverage: file logger, disabled default, persisted runtime control, app setting, exact prompts and outputs, timing, retries, streams, secret exclusion, failure isolation, and tests are each assigned to a task.
- Placeholder scan: no TBD or TODO implementation steps remain.
- Type consistency: the same `LLMTraceSink`, `llm_trace_enabled`, repository, and Bloc names are used throughout.
