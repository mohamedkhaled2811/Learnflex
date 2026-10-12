# LLM Request Tracing Design

## Goal

Make it possible to inspect the exact LLM requests, their timing and retries, and any model output or failure, using a local log file controlled by an app setting.

## Current context

The Python sidecar constructs prompts and owns all outbound LLM HTTP requests. The Flutter app communicates with the sidecar over its authenticated loopback HTTP client and uses GetIt for core dependency registration. Flutter Bloc is available but is not currently used. Therefore, trace capture belongs in the sidecar, while the setting belongs in Flutter presentation and communicates with the sidecar through a repository.

## Architecture

### Sidecar trace seam

Add a small trace-sink interface that accepts structured LLM trace events. LLM request code depends on this interface rather than a concrete file or console logger. Supply a no-op sink while tracing is disabled and a rotating JSONL file sink when it is enabled. Inject the sink through the sidecar's LLM construction path, including model-list, test, analysis, card, and chat requests.

The file sink writes to `logs/llm-trace.log` beneath the sidecar's existing application-support data directory. Rotate at 10 MiB and retain three backup files. It is process-local and serializes concurrent writes so each JSON record remains one line.

### Flutter setting

Add a persisted `llm_trace_enabled` setting, defaulting to `false`. Add a small Bloc-backed control to the existing provider settings view. The Bloc depends on a tracing repository registered with GetIt; the repository uses the existing `SidecarClient` to read or update the sidecar setting. Enabling or disabling tracing applies immediately and persists across app restarts. Display the trace file path when tracing is enabled.

### Request lifecycle records

Use JSONL records with a correlation ID and timestamps so concurrent requests can be reconstructed without interleaving ambiguity. Record request start and completion/failure events for each HTTP attempt. Include:

- timestamp, request ID, attempt number, method, endpoint path, model, and elapsed duration;
- the exact JSON request payload, including messages, schema/response format, model, and generation options;
- HTTP response status and the model's returned content when available;
- timeout, transport, HTTP, and parse failures when they occur.

Retries and JSON repair attempts are separate HTTP attempts with their actual payloads. Streaming chat records the request once and records the assembled output and terminal result. Model-list requests have no prompt but record the model-list result. Never record authorization headers, API keys, or URL credentials. The implementation should not print full trace payloads to the console.

## Enablement and file handling

Tracing is off on first run. The app setting toggles it at runtime through an authenticated sidecar endpoint and persists the state in the sidecar database. The logger checks the setting before writing request contents. The file is local diagnostic data; no trace upload or external transmission is added.

## Failure behavior

Failure to write a trace record must not fail, delay, or cancel an LLM request. Trace write errors go through the sidecar's standard logger with a concise message that excludes request contents. When tracing is disabled, the no-op implementation performs no file creation or payload serialization for logging.

## Tests

- Sidecar unit tests verify disabled tracing writes nothing, enabled tracing records exact request/response data and timing fields, retry attempts correlate correctly, streaming output is captured, secrets are excluded, and trace-write failure does not change the LLM result.
- Sidecar endpoint tests verify the persisted setting defaults off and changes immediately.
- Flutter Bloc tests verify initial load and enable/disable states, including repository errors.
- Flutter repository and GetIt tests verify the authenticated sidecar calls and registrations.
- Flutter widget tests verify the setting and trace file path are shown accurately.

## Scope

This change adds a local trace file and an app setting to control it. It does not add a full trace viewer, upload traces, persist model responses outside the trace file, or change provider request behavior.
