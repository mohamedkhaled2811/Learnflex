# Sidecar Request Lifecycle Implementation Plan

> **For agentic workers:** execute each task in order, writing and running the failing test before the implementation. Keep the current issue worktree and its existing edits intact.

**Goal:** Give sidecar requests appropriate cancellation boundaries while keeping one reusable HTTP client alive for the app lifetime.

**Architecture:** `SidecarClient` owns one `HttpClient`; each call owns its request and response resources. Non-streaming calls have no global deadline because some routes wait for longer sidecar operations; an explicit per-operation deadline aborts only that call's I/O. SSE has no inactivity timeout and cleans up only its response when its consumer cancels. `SidecarLauncher` owns one 30-second startup deadline across health attempts, while the app lifecycle owner closes the client before stopping the sidecar process.

**Tech Stack:** Dart 3.13, Flutter test, `dart:io` `HttpClient`, local `HttpServer` integration tests.

## Global Constraints

- Keep `HttpClient.connectionTimeout` at 5 seconds.
- Do not apply a blanket deadline to `send`; LLM test, LLM card generation, and subtitle extraction have longer operation-specific budgets.
- Bound sidecar startup health polling to 30 seconds total, including each in-flight attempt and retry delay.
- Do not apply an idle/read timeout to SSE.
- Never close the shared `HttpClient` to cancel one request; close it idempotently only at app teardown.
- Close the client before stopping the launcher; keep the launcher's stdin EOF shutdown.

---

### Task 1: Request-scoped `send` cleanup

**Files:**
- Modify: `app/lib/core/sidecar/sidecar_client.dart`
- Create: `app/test/core/sidecar/sidecar_client_test.dart`

**Interfaces:**
- Keep `send(String method, String path, [Object? body])` returning the decoded response map.
- Preserve existing `Failure` mapping; an explicitly configured timeout remains a `NetworkFailure` through `toFailure`.
- Retain request and response-stream handles so timeout cleanup never requires closing the shared client.

- [ ] Write integration tests with a local `HttpServer` for a stalled response body, timeout classification, request cleanup, and a successful subsequent request through the same client.
- [ ] Run the focused test and confirm it fails because the current request has no reliable total deadline/body cancellation.
- [ ] Keep the elapsed-deadline cleanup available for operations that explicitly configure a deadline; do not set a global `send` deadline.
- [ ] Run the focused test and confirm timeout plus shared-client reuse pass.

### Task 2: SSE cancellation and total startup budget

**Files:**
- Modify: `app/lib/core/sidecar/sidecar_client.dart`
- Modify: `app/lib/core/sidecar/sidecar_launcher.dart`
- Create or extend: `app/test/core/sidecar/sidecar_client_test.dart`
- Create: `app/test/core/sidecar/sidecar_launcher_test.dart` if startup policy is extracted into a testable unit.

**Interfaces:**
- `events(String path, {Object? body})` remains a decoded stream and has no read/idle timeout.
- Health polling retains a single 30-second deadline; each request and delay is bounded by remaining time. Non-streaming operations use their own endpoint budgets.

- [ ] Write a local-server test that cancels an SSE subscription, observes that its response is stopped, and then successfully sends another request on the same client.
- [ ] Run it and confirm it exposes any missing response cleanup.
- [ ] Implement response-scoped cleanup in `finally`, without closing the shared client.
- [ ] Write a short-budget startup polling test proving an in-flight health call plus retry delays cannot exceed the configured total budget materially.
- [ ] Run it and confirm the current attempt-count loop fails the test.
- [ ] Implement monotonic elapsed-time accounting and stop polling when the one startup deadline expires.
- [ ] Run focused tests and confirm SSE cancellation and startup deadline behavior.

### Task 3: App ownership and decision record

**Files:**
- Review/modify: `app/lib/app_lifecycle.dart`
- Review/modify: `app/lib/core/di/injection.dart`
- Modify: `docs/DECISIONS.md`
- Create or extend: `app/test/app_lifecycle_test.dart`

**Interfaces:**
- `appShutdown()` resolves the registered client and launcher at the app lifecycle boundary.
- `SidecarClient.close()` remains idempotent and is not registered as a GetIt reset disposer.

- [ ] Add a lifecycle test asserting client close occurs before launcher stop and that dependency reset follows.
- [ ] Run it and confirm it fails if ownership or order is wrong.
- [ ] Keep or adjust app teardown to enforce that order without tying close to `PlayerScreen.dispose()` or `resetDependencies()`.
- [ ] Update `docs/DECISIONS.md` to state the owner, 5-second connection and 30-second overall-startup budgets, the lack of a blanket `send` deadline, and that SSE has no idle/read timeout.
- [ ] Run all Flutter tests and static analysis; inspect the final diff and whitespace.
