# Phase 0 skeleton (P0-1 … P0-7) — Learning Notes

**Date:** 2026-10-08
**Scope:** The whole Phase 0 skeleton: a Flutter desktop player that starts a Python sidecar, talks to it over authenticated HTTP and SSE, keeps a migrated SQLite database, and draws the Cinema Glass UI over a playing video.
**Files touched:** ~95 files across 8 commits (about 70 of them are Flutter's generated `linux/`, `windows/`, `macos/` runners; ~20 are hand-written)

---

## 1. What we built

Learnflex is two processes. The **app** (`app/`, Flutter + media_kit/libmpv) plays a video file and draws a frosted-glass panel and control bar over it. On launch it starts the **sidecar** (`sidecar/`, FastAPI + SQLite), a local Python HTTP server that will later do subtitles, LLM analysis and chat. The app picks a free port and a random token, starts the sidecar with them, waits until `/health` answers, and can then read a stream of progress events from it (demonstrated with the 10-second "Run demo job" card). The sidecar creates and migrates `learnflex.sqlite` before it starts serving, and it exits by itself when the app exits, even if the app crashed.

Verified today: `uv run pytest` → 9 passed; `flutter run -d linux` builds, plays `test-media/h264_aac.mp4`, the sidecar answers `/health`, and no sidecar process is left after the window closes.

---

## 2. Files to review

These are already committed, so the groups below follow the existing commits. They are ordered by where a bug is most likely to hide, not by date. Generated platform files (`app/linux/**`, `app/windows/**`, `app/macos/**` except the entitlements, `pubspec.lock`, `uv.lock`, icons) are left out. They are Flutter/uv output and only worth a glance.

### Commit a71df9a: `P0-4: app starts the sidecar on a free port with a random token and it exits with the app`

All the process-lifecycle code: two processes that have to agree on a port, a token, and when to die.

| File | What changed | Needs attention? |
|------|--------------|------------------|
| [`app/lib/sidecar.dart:47`](../../app/lib/sidecar.dart#L47) | Free port, random token, spawn, health poll | Port race between `socket.close()` and the sidecar binding it (marked `ponytail:`) |
| [`app/lib/sidecar.dart:56`](../../app/lib/sidecar.dart#L56) | Token passed as a command-line argument | Any local user can read it from `/proc/<pid>/cmdline` / `ps`; fine for a single-user desktop, revisit before shipping |
| [`app/lib/sidecar.dart:104`](../../app/lib/sidecar.dart#L104) | Finds `sidecar/main.py` by walking up from the executable | Dev-only; a release build will throw `StateError` until PyInstaller packaging lands |
| [`sidecar/main.py:47`](../../sidecar/main.py#L47) | `exit_on_stdin_eof` thread → `os._exit(0)` | Hard exit skips cleanup; safe for SQLite (journal rolls back), not for half-written temp files later |
| [`sidecar/tests/test_lifecycle.py`](../../sidecar/tests/test_lifecycle.py) | Spawns real process, closes stdin, expects exit 0 | clean |
| [`docs/DECISIONS.md`](../../docs/DECISIONS.md) | Lifecycle decision recorded | clean |

### Commit fcb166e: `P0-5: SQLite schema migration and runner`

The schema and the code that changes it. Mistakes here last, because they end up in users' databases.

| File | What changed | Needs attention? |
|------|--------------|------------------|
| [`sidecar/db.py:25`](../../sidecar/db.py#L25) | Numbered migrations, `PRAGMA user_version` | A file without a number prefix crashes with `ValueError`; two files with the same number → the second is silently skipped |
| [`sidecar/migrations/001_initial.sql`](../../sidecar/migrations/001_initial.sql) | Spec schema verbatim, 11 tables | No indexes on foreign-key columns (see §7); no `ON DELETE` rules, so deleting a `media` row with children fails |
| [`sidecar/tests/test_db.py`](../../sidecar/tests/test_db.py) | New DB, idempotent rerun, numeric order, rollback | clean. The numeric-order test (`10` vs `2`) catches a real bug |

### Commit f43e18c: `P0-6: SSE progress events from sidecar to app with a 10 s demo job`

One route and one client that stream events end to end.

| File | What changed | Needs attention? |
|------|--------------|------------------|
| [`app/lib/sidecar.dart:25`](../../app/lib/sidecar.dart#L25) | `Sidecar.events()` SSE reader on `dart:io` | Only single-line `data:` events (marked `ponytail:`); a new `HttpClient` per stream |
| [`app/lib/main.dart:208`](../../app/lib/main.dart#L208) | `DemoJob.run` reads progress events | `setState` after dispose if the card is unmounted mid-stream; no `mounted` check (scaffolding, goes away in P2-4) |
| [`sidecar/main.py:32`](../../sidecar/main.py#L32) | `/demo/progress` StreamingResponse | `steps=0` → `ZeroDivisionError` → 500; scaffolding only |
| [`sidecar/tests/test_api.py:25`](../../sidecar/tests/test_api.py#L25) | Asserts event sequence `[0, .25, .5, .75, 1]` | clean (three blank lines at L22–24, cosmetic) |

### Commit 2168cd3: `P0-3: FastAPI sidecar with /health, bearer-token check, 127.0.0.1 only`

The trust boundary between the local network and the sidecar.

| File | What changed | Needs attention? |
|------|--------------|------------------|
| [`sidecar/main.py:19`](../../sidecar/main.py#L19) | `create_app(token)`, global auth dependency | clean. Constant-time compare, applies to every route |
| [`sidecar/main.py:63`](../../sidecar/main.py#L63) | Binds `127.0.0.1` only | clean |
| [`sidecar/pyproject.toml`](../../sidecar/pyproject.toml) | fastapi, uvicorn; pytest + `httpx2` dev | clean (tests green) |
| [`sidecar/.python-version`](../../sidecar/.python-version) | Pins 3.12 | clean |

### Commit 2800ebc: `P0-7: Cinema Glass theme tokens and glass widgets over the playing video`

UI only. No logic, so a bug here shows up on screen, not in the data.

| File | What changed | Needs attention? |
|------|--------------|------------------|
| [`app/lib/main.dart:102`](../../app/lib/main.dart#L102) | Static layout: video, top bar, control bar, panel | Video is `Positioned.fill`, so the panel covers its right edge; DECISIONS says the video area should keep the panel width clear for subtitles (needed by P1-8) |
| [`app/lib/glass.dart:114`](../../app/lib/glass.dart#L114) | `CtlButton` uses `onPressed ?? () {}` | Intentional: looks enabled, does nothing until P1-1 |
| [`app/lib/glass.dart`](../../app/lib/glass.dart) | `GlassPanel`, `PillTabs`, `ControlBar`, timeline painter | clean |
| [`app/lib/theme.dart`](../../app/lib/theme.dart) | `Tokens` + `cinemaGlassTheme()` | clean |
| [`app/pubspec.yaml`](../../app/pubspec.yaml) | Bundled Outfit and Noto Naskh Arabic | `description` is still "A new Flutter project." |
| [`app/assets/fonts/`](../../app/assets/fonts/) | Variable TTFs + OFL licences | clean |

### Commits 39feaab + cf95dc4: `P0-2: Flutter desktop app with media_kit …` / `turn off macOS app sandbox`

The bare player and its platform shells.

| File | What changed | Needs attention? |
|------|--------------|------------------|
| [`app/lib/main.dart:79`](../../app/lib/main.dart#L79) | `open()` / `pick()` with video + "All files" groups | No error handling if libmpv can't play the file (P1-5 adds the error screen) |
| [`app/macos/Runner/Release.entitlements`](../../app/macos/Runner/Release.entitlements) | Sandbox off | Rules out the Mac App Store; deliberate |
| `app/linux/**`, `app/windows/**`, `app/macos/**` | Generated by `flutter create` | Linux logs `EGL display or context is invalid` → software video output (DECISIONS P0-2) |

### Commit d866b76: `P0-1: repo layout, README with dev setup, shared schemas`

| File | What changed | Needs attention? |
|------|--------------|------------------|
| [`shared/schemas/card_pass.schema.json`](../../shared/schemas/card_pass.schema.json) | LLM card output schema | Not used by code yet (P1-9 / P2-3) |
| [`shared/schemas/expression_pass.schema.json`](../../shared/schemas/expression_pass.schema.json) | LLM expression output schema | Not used by code yet |
| [`README.md`](../../README.md) | Dev setup for both halves | Says `flutter run`; on this machine Flutter is at `~/flutter/bin` and not on `PATH` |
| [`.gitignore`](../../.gitignore) | Ignores venv, build, `*.sqlite`, test media | clean |

No **BLOCKING** items.

---

## 3. Design patterns used (and why)

- **Sidecar process** (in `app/lib/sidecar.dart:Sidecar.start` and `sidecar/main.py`). A sidecar is a helper process that runs next to the main app and talks to it over a local channel. This lets the Python ecosystem (pysubs2, spaCy, faster-whisper, FSRS) do the heavy work while Flutter does UI and playback. The obvious alternative was to rewrite those libraries in Dart or to bind them with FFI (calling native code directly), and neither has mature equivalents.
- **Factory function for the web app** (`create_app(token)` in `sidecar/main.py:19`). The token is captured in a closure (a function that remembers variables from where it was defined) instead of a global. Tests build their own app with `create_app("s3cret")` and never touch `argv`. This is the smallest form of dependency injection (passing in what a component needs instead of letting it find it).
- **Private constructor + async static factory** (`Sidecar._` / `Sidecar.start()` in `sidecar.dart:13,45`). A `Sidecar` object can only exist after the process is running and healthy, so a "half-started" instance can never be used. Dart constructors can't be `async`, so this is the standard way to do it.
- **Parent-death signal through a pipe** (`--watch-stdin` + `exit_on_stdin_eof`, `main.py:47`). One mechanism covers every way the app can exit: normal quit, crash, and `kill -9`. Shutdown hooks only cover the first.
- **Versioned migrations** (`db.py:migrate`). It works like Rails or Flyway, but with no tool, just `PRAGMA user_version` (an integer SQLite stores in the file header for the app's own use).
- **Design tokens** (`theme.dart:Tokens`). All colors and sizes live in one place and the widgets refer to them by name.
- **Async generator for streams** (`Sidecar.events` is `async*`). The caller writes `await for`, and cancelling the loop runs the `finally` that closes the HTTP client.

**Deliberately not used:** no repository/DAO layer over SQLite (there is nothing to query yet), no state-management package (Provider/Riverpod) because two `StatefulWidget`s don't need one, no `SseClient` package because 15 lines of `dart:io` do it, and no WebSocket because the traffic is one-way.

---

## 4. SOLID principles applied

- **Single Responsibility** — `db.py` only opens and migrates the database. `main.py` wires HTTP. `sidecar.dart` only owns the process and its transport. `glass.dart` is pure presentation, and `theme.dart` holds only values. The weak spot is `main.dart`, which holds the screen layout, the file picker, *and* the `DemoJob` scaffolding. That's fine now, but the panel content will need its own file once Feed/Cards/Chat get real.
- **Open/Closed** — To add a migration you drop in `002_*.sql` and the runner doesn't change. To add a route you add a function in `create_app`, and auth applies to it automatically because it is an app-level dependency (`FastAPI(dependencies=[...])`). To add a panel tab you add a label to `PillTabs.labels`.
- **Liskov Substitution** — No inheritance besides Flutter's `StatelessWidget`/`StatefulWidget`/`CustomPainter`, whose contracts are honored (for example, `shouldRepaint` compares `progress`). Nothing else applies.
- **Interface Segregation** — Widgets take only what they use: `ControlBar` takes `progress` and `time`, not a `Player`. `DemoJob` takes a `Future<Sidecar>`, not the whole screen state.
- **Dependency Inversion** — It's partial. `PlayerScreen` receives `Future<Sidecar>` from `main()` instead of starting the sidecar itself, which is a seam (a point where you can swap the dependency, for example in widget tests). But it's a concrete class, not an interface. That's fine with only one implementation. Add an interface only when a fake is actually needed in a Flutter test.

---

## 5. Scalability and performance

- **Hot path:** video decoding and rendering in libmpv/media_kit. It's also the only measured problem: on this Linux box the `EGL display or context is invalid` fallback means every frame goes through a CPU copy. A 1080p H.264 file plays fine; 4K HEVC (P1-14) may not. Second-hottest: the `BackdropFilter` blur in `GlassPanel`, which re-blurs whatever is behind it **every video frame** because the video under it keeps changing. Three glass surfaces (top button, control bar, 420 px panel) at sigma 22 is real GPU work.
- **Bottlenecks under load:** "load" here means a single user. What gives way first is GPU/CPU time per frame (software video + blur), not the sidecar. On the sidecar side, uvicorn runs one worker process. CPU-bound jobs later (spaCy, whisper) will block the event loop unless they run in a thread or process pool.
- **Horizontal vs vertical:** Not relevant. It's one desktop user with one sidecar. All state is in one SQLite file, by design.
- **Caching opportunities:** none worth adding yet. Later, `analyses.cache_key` is the main cache (spec). A cache in front of `/health` would just hide a dead sidecar.

---

## 6. Time and space complexity

| Function | Time | Space | Notes |
|----------|------|-------|-------|
| `db.migrate` | O(m log m + Σ script size) | O(largest script) | m = migration files; the sort dominates only in theory |
| `create_app.check_token` | O(t) | O(t) | t = token length; constant-time *compare* means it doesn't exit early on the first mismatched byte |
| `demo_progress.events` | O(steps) | O(1) | the generator yields one event at a time |
| `Sidecar.events` | O(bytes received) | O(longest line) | `LineSplitter` buffers one line at a time |
| `Sidecar._waitForHealth` | O(k) requests, k ≤ 300 | O(1) | ~30 s worst case before giving up |
| `Sidecar._command` | O(depth of executable path) | O(1) | one `existsSync` per parent directory |
| `_TimelinePainter.paint` | O(1) | O(1) | P2-6 markers make it O(markers) |

No hidden quadratic behavior.

---

## 7. Database concerns

- **N+1 queries** (one query, then one more for every row it returned, so 50 rows means 51 round trips) — n/a, no queries yet. This will matter first in P2-7 (cards → `card_occurrences`) and P3-3 (vocabulary list). Fetch with a `JOIN` or `WHERE card_id IN (…)`.
- **Indexes** — Only primary keys and `analyses.cache_key UNIQUE` have indexes. SQLite does **not** index foreign-key columns automatically, and every one of these will be filtered on: `subtitle_sources.media_id`, `analyses.source_id`/`profile_id`, `cards.analysis_id`, `vocabulary.profile_id` (+ `due_at` for review), `chat_messages(profile_id, media_id, position_ms)`. With `foreign_keys = ON`, deleting a parent row also scans each child table without an index. Add these in a `002_indexes.sql` when the first query that needs them is written.
- **Transaction scope** — Each migration file runs in one transaction together with its `user_version` bump (`db.py:30`). That's the right size: a failed migration leaves the version unchanged, which `test_failed_migration_rolls_back_and_keeps_version` proves. One catch: a migration file must not contain its own `BEGIN`/`COMMIT`.
- **Locking** — n/a for now. Later: one writer at a time. Set `PRAGMA journal_mode = WAL` (write-ahead log, which lets readers keep reading while one writer writes) and a `busy_timeout` before the analysis job writes while chat reads.
- **Connection pooling** — n/a. `connect()` makes a fresh connection, and SQLite connections are cheap. Note that `PRAGMA foreign_keys = ON` is per connection, so every connection must go through `db.connect`, not `sqlite3.connect`.
- **Read/write split** — n/a (single file, no replicas).
- **Pagination** — n/a yet. For the vocabulary screen use keyset pagination (`WHERE created_at < ? ORDER BY created_at DESC LIMIT 50`, which jumps straight to the next page) instead of `OFFSET`, which re-reads all skipped rows.
- **Migrations** — The runner applies them at startup before serving, so there are no concurrent users during a migration. SQLite `ALTER TABLE` is limited (no dropping or retyping columns in older versions). Big changes will need the "create new table, copy, drop, rename" approach.

---

## 8. Trade-offs vs alternatives we didn't pick

- **Decision:** Python sidecar over HTTP.
  - **Alternative:** Everything in Dart, or Python embedded through FFI.
  - **Why we picked this:** The NLP/ASR/subtitle libraries exist only in Python, and HTTP is easy to test with `curl` and pytest.
  - **What it costs us:** Two runtimes to ship (PyInstaller adds roughly 100+ MB), an extra startup delay before the sidecar is ready, and lifecycle code that wouldn't otherwise exist.

- **Decision:** Stop the sidecar when stdin reaches EOF.
  - **Alternative:** The app kills the sidecar in a shutdown hook, or the sidecar polls the parent PID.
  - **Why we picked this:** The OS closes the pipe on *every* exit, including crashes and `kill -9`. It's one mechanism with no polling and no platform-specific code.
  - **What it costs us:** The app can never close that stdin for any other reason. A Flutter hot restart leaves the old sidecar running until the app quits. `os._exit` skips Python cleanup.

- **Decision:** A random port and token passed as command-line arguments.
  - **Alternative:** A Unix domain socket or named pipe, or passing the token through stdin or an environment variable.
  - **Why we picked this:** It's simple, works the same on all three OSes, and the token is easy to see while debugging.
  - **What it costs us:** The token is visible in `ps` to other local users, and there is a small race between choosing the port and binding it.

- **Decision:** SSE (server-sent events) instead of WebSocket.
  - **Alternative:** WebSocket, or polling `/jobs/{id}`.
  - **Why we picked this:** Traffic is one-way, it's plain HTTP (the same auth header works), and it needed no new package on either side.
  - **What it costs us:** The app can't send anything back on the same connection (cancel needs a separate request), and our client is a 15-line parser that ignores multi-line `data:` fields and `id:`/`retry:`.

- **Decision:** A hand-written migration runner using `user_version`.
  - **Alternative:** Alembic, or `yoyo-migrations`.
  - **Why we picked this:** 20 lines, no dependency, and plain SQL that matches the spec.
  - **What it costs us:** No down-migrations, no checksum to catch an edited migration that was already applied, and the two silent edge cases noted in §2.

- **Decision:** Bundled variable fonts instead of `google_fonts`.
  - **Alternative:** Fetch them at runtime.
  - **Why we picked this:** The app works offline, and there is no network call that leaks usage.
  - **What it costs us:** About 420 KB more in the bundle, and font updates are manual.

- **Decision:** The sidecar is started from `main()` as a `Future`, not awaited before `runApp`.
  - **Alternative:** Show a splash screen until it's healthy.
  - **Why we picked this:** The video can play immediately, because playback doesn't need the sidecar.
  - **What it costs us:** Every feature that uses the sidecar has to `await` and handle failure itself (`DemoJob` shows the error text).

---

## 9. One Step Ahead

### 9a. Alternative implementation (different paradigm or pattern)

**Replace HTTP with JSON-RPC over the sidecar's stdin/stdout.** The pipe we already hold for the death signal *is* a channel. Instead of a port and a token, frame messages as newline-delimited JSON:

```dart
// app
final proc = await Process.start(python, [main, '--stdio']);
final replies = proc.stdout.transform(utf8.decoder).transform(const LineSplitter())
    .map((l) => jsonDecode(l) as Map<String, dynamic>);
var nextId = 0;
Stream<Map> call(String method, Map params) {
  final id = nextId++;
  proc.stdin.writeln(jsonEncode({'id': id, 'method': method, 'params': params}));
  return replies.where((m) => m['id'] == id).takeWhile((m) => m['done'] != true);
}
```

```python
# sidecar
for line in sys.stdin:                       # EOF here == app died, loop ends
    req = json.loads(line)
    for event in HANDLERS[req["method"]](**req["params"]):
        print(json.dumps({"id": req["id"], **event}), flush=True)
```

No port race, no token (only the parent can write to the pipe), and nothing for other local users to read. This is how LSP language servers talk to editors. It's the better choice **if the sidecar ever has to run on a locked-down machine where opening even a loopback port triggers a firewall prompt** (common on managed Windows). The cost: you lose `curl` and FastAPI's tooling, a long whisper job's output shares the pipe with chat streaming so you need multiplexing, and any stray `print()` corrupts the protocol.

### 9b. Predict the next requirement

> "If the sidecar crashes while I'm watching, the panel just breaks. Can it restart by itself and tell me?"

Today `PlayerScreen` holds a single `Future<Sidecar>` created once in `main()` (`main.dart:33`), so a dead sidecar stays dead. The change:

1. `sidecar.dart`: watch `process.exitCode` after start. On an unexpected exit, call `start()` again with backoff. Expose the current instance as a `ValueNotifier<Sidecar?>` (or a `Stream<Sidecar>`) instead of a fixed object.
2. `main.dart`: replace `Future<Sidecar>` in `PlayerScreen` and `DemoJob` with the notifier. Show a "Reconnecting…" chip in the panel.
3. Streams in flight (`Sidecar.events`) get a `SocketException`. Callers need to retry, or resume from a job ID, which is what P2-4's resumable job gives you.
4. The new process gets a new port and token, so anything that cached `sidecar.port` breaks. Nothing does today.

It's a moderate change: two files, roughly 40 lines. The coupling it exposes is that `Future<Sidecar>` is passed through constructors. Switching it to a listenable *before* P1 adds ten more consumers keeps this cheap.

### 9c. Concrete refactors

1. **`sidecar/db.py:25` — reject bad migration file names.** Parse with `re.fullmatch(r"(\d+)_.+\.sql", name)`, and raise on a non-match or a duplicate number. *Why:* Both failure modes are silent or confusing today, and migrations are where silent mistakes cost the most.
2. **`app/lib/main.dart:208` — guard `DemoJob.run` with `if (!mounted) return;`** before each `setState`, or delete `DemoJob` as soon as P2-4 lands. *Why:* It's a classic Flutter crash ("setState() called after dispose()"), and this card is the template people will copy for real jobs.
3. **`app/lib/main.dart:102` — make the video stop at the panel** (`right: Tokens.panelWidth + inset*2` when the panel is visible) instead of `Positioned.fill`. *Why:* DECISIONS says subtitles must never be covered. P1-8 builds the subtitle overlay on top of this, so fix it now while nothing depends on it.
4. **`app/lib/sidecar.dart:21` — send the token by stdin, not argv.** Write `token\n` to stdin as the first line and have the sidecar read it before starting its EOF watcher. *Why:* It removes the `ps` leak and keeps the stdin pipe as the death signal. It's about five lines on each side.

### 9d. How this code breaks

- **Bad input:** `/demo/progress?steps=0` divides by zero, and `steps=-1` yields nothing. A video path with no read permission → libmpv fails with no UI feedback (P1-5). A migration file named `init.sql` → `ValueError` at startup, so the sidecar never becomes healthy and the app reports "exited during startup" with the real cause only in the debug log. *Harden:* validate query params with FastAPI `Query(gt=0)`, and surface the sidecar's stderr in the error text.
- **Concurrency:** Two app instances get two sidecars on different ports, but they share **one** `learnflex.sqlite` in the same data dir. Concurrent migrations are serialized by SQLite's lock, but the second may see `database is locked`. *Harden:* single-instance lock in the app, or `busy_timeout`. The port race (`sidecar.dart:46`) could also make the sidecar fail to bind, and today that shows up as "exited during startup".
- **Failure of a dependency:** `sidecar/.venv` missing (no `uv sync`) → `Process.start` throws `ProcessException`, which shows in the demo card. Disk full during migration → the transaction rolls back and the version is unchanged, which is correct. libmpv missing on Linux → the app won't link at build time. EGL unavailable → software video (happening right now).
- **Scale:** 10× longer files are fine. 4K HEVC HDR × software output × three blurred glass panels is the realistic breaking point, measured in dropped frames. Hundreds of thousands of `cues` rows without an index on `source_id` lookups are fine (it's the PK prefix). `vocabulary` filtered by profile without an index becomes a full scan once it reaches thousands of rows.
- **Time:** `created_at INTEGER` has no defined unit or zone. Pick epoch milliseconds UTC and write it in DECISIONS before the first insert. A system clock jump doesn't affect the health poll, which counts iterations rather than wall time (good).
- **Edge cases unique to this domain:** Any local process can hit the sidecar's port, but without the token it gets 401. A browser page can do the same via DNS rebinding (a trick where a website's domain is made to resolve to `127.0.0.1` so the browser talks to your local server), but the token still blocks it, which is why the token check covers `/health` too. Hot restart in development leaks one sidecar per restart. Arabic text in the panel needs `Tokens.arabic` *and* right-to-left text direction, and the font alone does not flip direction.

---

## Glossary

- **Async generator (`async*`)** — A Dart function that `yield`s values over time as a `Stream`. The caller consumes it with `await for`.
- **BackdropFilter** — A Flutter widget that applies an image filter (here a blur) to whatever is painted *behind* it.
- **Bearer token** — A secret sent as `Authorization: Bearer <token>`. Whoever has it is allowed in.
- **Closure** — A function that keeps access to variables from the scope where it was created (`check_token` keeps `expected`).
- **Constant-time comparison (`secrets.compare_digest`)** — A string compare whose duration doesn't depend on where the first mismatch is, so an attacker can't guess a secret byte by byte by timing responses.
- **Dependency injection (DI)** — Giving a component what it needs (here the token or the `Future<Sidecar>`) instead of letting it fetch it itself.
- **DNS rebinding** — An attack where a website's domain is made to resolve to `127.0.0.1` so the victim's browser sends requests to local services.
- **EGL** — The Linux/embedded API that connects OpenGL rendering to a window. When it's unavailable, media_kit copies frames through the CPU.
- **EOF (end of file)** — What a reader gets when the other end of a pipe or file is closed. Our sidecar treats it as "the app is gone".
- **FFI (foreign function interface)** — Calling code written in another language (for example C) directly from Dart or Python.
- **Foreign key (FK)** — A column that must match a primary key in another table. SQLite enforces it only with `PRAGMA foreign_keys = ON`, per connection.
- **Impeller** — Flutter's newer rendering engine (it replaced Skia on most platforms).
- **JSON-RPC** — A simple request/response protocol: `{"id", "method", "params"}` in, `{"id", "result"}` out.
- **Keyset pagination (cursor pagination)** — Fetching the next page with `WHERE key < last_seen LIMIT n` instead of `OFFSET`, so deep pages stay fast.
- **libmpv** — The library form of the mpv video player, which media_kit uses for decoding and playback.
- **Migration** — A versioned, ordered change to a database schema, applied once.
- **N+1 queries** — One query, then one more for every row it returned.
- **OFL (SIL Open Font License)** — The license the bundled fonts use. You may ship the fonts if the license text ships with them.
- **`PRAGMA user_version`** — An integer in the SQLite file header that the app can use however it likes. We use it as the schema version.
- **PyInstaller** — A tool that bundles a Python program and its interpreter into one executable.
- **Seam** — A place in the code where you can swap one implementation for another (for example a fake in tests) without editing the caller.
- **Sidecar** — A helper process that runs alongside the main app and talks to it over a local channel.
- **SSE (server-sent events)** — A one-way HTTP stream of `data: …\n\n` messages from server to client (`text/event-stream`).
- **TOCTOU (time-of-check to time-of-use)** — A race where something checked as true (the port is free) stops being true before it's used.
- **Transaction** — A group of database changes that either all apply or none do.
- **WAL (write-ahead logging)** — A SQLite journal mode where readers aren't blocked by a writer.

---

## Open questions

- Should the sidecar token move off the command line (§9c.4) now, or at release packaging?
- Is the EGL → software-video fallback on Linux acceptable, or should we test `--no-enable-impeller` / a newer media_kit before P1-14?
- Units for every `*_at INTEGER` column (epoch ms UTC?) need to be written into DECISIONS before the first insert.
- Do two app instances need to be prevented (shared SQLite, two sidecars), or is "last writer wins" acceptable?
- `flutter` isn't on `PATH` here. Should the README mention `~/flutter/bin`, or is that machine-specific?
