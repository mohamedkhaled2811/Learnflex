"""Learnflex sidecar. The app starts it with a free port and a random token."""

import argparse
import secrets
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


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, required=True)
    parser.add_argument("--token", required=True)
    parser.add_argument("--data-dir", type=Path, required=True)
    args = parser.parse_args()
    migrate(args.data_dir / "learnflex.sqlite")
    uvicorn.run(create_app(args.token), host="127.0.0.1", port=args.port)


if __name__ == "__main__":
    main()
