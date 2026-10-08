# Learnflex

A desktop video player that turns any movie or episode into a language lesson. See [docs/SPEC.md](docs/SPEC.md) for what it does and [docs/PLAN.md](docs/PLAN.md) for the build order.

```
app/              Flutter desktop app (plays video through media_kit / libmpv)
sidecar/          Python service (FastAPI): subtitles, analysis, chat, SQLite
shared/schemas/   JSON schemas used by both
docs/             spec, plan and DECISIONS.md
test-media/       sample files for the playback test matrix (gitignored)
```

## Dev setup

### Sidecar

Needs Python 3.11+ and [uv](https://docs.astral.sh/uv/).

```bash
cd sidecar
uv sync
uv run pytest
uv run python main.py --port 8765 --token dev --data-dir ../.dev-data
curl -H "Authorization: Bearer dev" http://127.0.0.1:8765/health
```

The app starts the sidecar itself (using `sidecar/.venv`, so run `uv sync` first) with a free port and a random token, and the sidecar exits when the app does. Running it by hand is only for development.

### App

Needs the Flutter SDK (stable, desktop enabled) and:

- **Linux:** `clang cmake ninja-build pkg-config libgtk-3-dev libmpv-dev`
- **Windows:** Visual Studio with "Desktop development with C++" (libmpv is bundled)
- **macOS:** Xcode (libmpv is bundled)

```bash
cd app
flutter pub get
flutter run -d linux   # or windows / macos
```
