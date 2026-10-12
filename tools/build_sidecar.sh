#!/usr/bin/env bash
# Freeze the sidecar into sidecar/dist/learnflex-sidecar/ (PyInstaller one-dir).
# Copy that folder next to the app executable; Sidecar._command() looks for it there.
set -euo pipefail
cd "$(dirname "$0")/../sidecar"
# Own venv on uv's Python: PyInstaller needs libpython, which distro Pythons often lack.
export UV_PROJECT_ENVIRONMENT=.venv-build UV_PYTHON_PREFERENCE=only-managed

uv sync --frozen --no-dev
uv run --no-sync --with pyinstaller pyinstaller main.py \
  --name learnflex-sidecar --noconfirm --clean --console \
  --add-data services/prompts:services/prompts --add-data database/migrations:database/migrations \
  --collect-all spacy --collect-all en_core_web_sm --collect-all thinc \
  --collect-all wordfreq --collect-all faster_whisper --collect-all ctranslate2 \
  --collect-all av --collect-submodules uvicorn --collect-submodules keyring --collect-submodules alembic

# services/prompts looks for shared/schemas next to _internal/, as it sits next to sidecar/ in the repo.
mkdir -p dist/learnflex-sidecar/shared
cp -r ../shared/schemas dist/learnflex-sidecar/shared/
