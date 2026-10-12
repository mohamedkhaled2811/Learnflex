"""Learnflex sidecar. The app starts it with a free port, a random token and its data folder."""

import argparse
import os
import sys
import threading
from pathlib import Path

import uvicorn

from database.engine import sqlite_url
from server import create_app


def exit_on_stdin_eof():
    # The app keeps our stdin open; the OS closes it when the app exits or crashes.
    sys.stdin.read()
    os._exit(0)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, required=True)
    parser.add_argument("--token", required=True)
    parser.add_argument("--data-dir", type=Path, required=True)
    parser.add_argument("--database-url", help="any SQLAlchemy URL; default: SQLite in the data folder")
    parser.add_argument("--watch-stdin", action="store_true", help="exit when stdin closes (the app holds it open)")
    args = parser.parse_args()
    if args.watch_stdin:
        threading.Thread(target=exit_on_stdin_eof, daemon=True).start()
    args.data_dir.mkdir(parents=True, exist_ok=True)
    url = args.database_url or sqlite_url(args.data_dir / "learnflex.sqlite")
    uvicorn.run(create_app(args.token, url, args.data_dir), host="127.0.0.1", port=args.port)


if __name__ == "__main__":
    main()
