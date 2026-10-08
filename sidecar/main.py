"""Learnflex sidecar. The app starts it with a free port and a random token."""

import argparse
import os
import secrets
import sys
import threading
from pathlib import Path

import uvicorn
from fastapi import Depends, FastAPI, Header, HTTPException

from db import migrate


def create_app(token: str) -> FastAPI:
    expected = f"Bearer {token}".encode()

    def check_token(authorization: str = Header("")):
        if not secrets.compare_digest(authorization.encode(), expected):
            raise HTTPException(401, "Missing or wrong token")

    app = FastAPI(dependencies=[Depends(check_token)])

    @app.get("/health")
    def health():
        return {"status": "ok"}

    return app


def exit_on_stdin_eof():
    # The app keeps our stdin open; the OS closes it when the app exits or crashes.
    sys.stdin.read()
    os._exit(0)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, required=True)
    parser.add_argument("--token", required=True)
    parser.add_argument("--data-dir", type=Path, required=True)
    parser.add_argument("--watch-stdin", action="store_true", help="exit when stdin closes (the app holds it open)")
    args = parser.parse_args()
    if args.watch_stdin:
        threading.Thread(target=exit_on_stdin_eof, daemon=True).start()
    migrate(args.data_dir / "learnflex.sqlite")
    uvicorn.run(create_app(args.token), host="127.0.0.1", port=args.port)


if __name__ == "__main__":
    main()
