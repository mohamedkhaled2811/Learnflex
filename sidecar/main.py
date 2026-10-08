"""Learnflex sidecar. The app starts it with a free port and a random token."""

import argparse
import asyncio
import json
import os
import secrets
import sys
import threading
import time
from pathlib import Path

import uvicorn
from fastapi import Depends, FastAPI, Header, HTTPException
from fastapi.responses import StreamingResponse
from pydantic import BaseModel

from db import migrate, session
from media import media_id, probe


class OpenRequest(BaseModel):
    path: str


class Position(BaseModel):
    position_ms: int


def create_app(token: str, db_path: Path) -> FastAPI:
    expected = f"Bearer {token}".encode()

    def check_token(authorization: str = Header("")):
        if not secrets.compare_digest(authorization.encode(), expected):
            raise HTTPException(401, "Missing or wrong token")

    app = FastAPI(dependencies=[Depends(check_token)])

    @app.get("/health")
    def health():
        return {"status": "ok"}

    @app.get("/demo/progress")
    async def demo_progress(seconds: float = 10, steps: int = 20):
        """Fake job that reports progress over SSE; proves the event path end to end."""

        async def events():
            for i in range(steps + 1):
                yield f"data: {json.dumps({'progress': i / steps})}\n\n"
                if i < steps:
                    await asyncio.sleep(seconds / steps)

        return StreamingResponse(events(), media_type="text/event-stream")

    @app.post("/media/open")
    def open_media(req: OpenRequest):
        path = Path(req.path)
        if not path.is_file():
            raise HTTPException(404, f"No such file: {path}")
        mid = media_id(path)
        with session(db_path) as conn:
            # Same content under a new name: keep the row, update the path.
            conn.execute(
                "INSERT INTO media (id, path, title, created_at) VALUES (?, ?, ?, ?)"
                " ON CONFLICT(id) DO UPDATE SET path = excluded.path",
                (mid, str(path), path.stem, int(time.time() * 1000)),
            )
            title, position = conn.execute(
                "SELECT title, last_position_ms FROM media WHERE id = ?", (mid,)
            ).fetchone()
        return {"media_id": mid, "title": title, "last_position_ms": position}

    @app.post("/media/probe")
    def probe_media(req: OpenRequest):
        path = Path(req.path)
        if not path.is_file():
            raise HTTPException(404, f"No such file: {path}")
        return probe(path)

    @app.put("/media/{mid}/position")
    def save_position(mid: str, body: Position):
        with session(db_path) as conn:
            updated = conn.execute(
                "UPDATE media SET last_position_ms = ? WHERE id = ?", (body.position_ms, mid)
            ).rowcount
        if not updated:
            raise HTTPException(404, "Unknown media id")
        return {"ok": True}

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
    db_path = args.data_dir / "learnflex.sqlite"
    migrate(db_path)
    uvicorn.run(create_app(args.token, db_path), host="127.0.0.1", port=args.port)


if __name__ == "__main__":
    main()
