"""Learnflex sidecar. The app starts it with a free port and a random token."""

import argparse
import asyncio
import hashlib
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
from typing import Literal

from pydantic import BaseModel

from db import migrate, session
from media import media_id, probe, subtitle_sources
from subtitles import extract, parse


class OpenRequest(BaseModel):
    path: str


class Position(BaseModel):
    position_ms: int


class Offset(BaseModel):
    offset_ms: int


class LoadSubtitles(BaseModel):
    media_id: str
    kind: Literal["external", "embedded"]
    locator: str  # file path, or the stream index for embedded tracks
    codec: str
    lang: str | None = None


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
            title, position, offset = conn.execute(
                "SELECT title, last_position_ms, subtitle_offset_ms FROM media WHERE id = ?", (mid,)
            ).fetchone()
        return {
            "media_id": mid,
            "title": title,
            "last_position_ms": position,
            "subtitle_offset_ms": offset,
            "subtitle_sources": subtitle_sources(path, probe(path).get("streams", [])),
        }

    @app.post("/subtitles/load")
    def load_subtitles(req: LoadSubtitles):
        """Parse one source into cues and store them; a source already stored is read back instead."""
        with session(db_path) as conn:
            row = conn.execute("SELECT path FROM media WHERE id = ?", (req.media_id,)).fetchone()
        if row is None:
            raise HTTPException(404, "Unknown media id")
        video = Path(row[0])
        if req.kind == "external":
            sub = Path(req.locator)
            if not sub.is_file():
                raise HTTPException(404, f"No such file: {sub}")
            data = sub.read_bytes()
            content_hash = hashlib.sha256(data).hexdigest()
        else:
            data = None
            content_hash = f"{req.media_id}:{req.locator}"  # an embedded track changes only with the file

        with session(db_path) as conn:
            hit = conn.execute(
                "SELECT id FROM subtitle_sources WHERE media_id = ? AND kind = ? AND locator = ? AND content_hash = ?",
                (req.media_id, req.kind, req.locator, content_hash),
            ).fetchone()
            if hit:
                rows = conn.execute(
                    "SELECT idx, start_ms, end_ms, text, raw_text FROM cues WHERE source_id = ? ORDER BY idx", hit
                ).fetchall()
                keys = ("index", "start_ms", "end_ms", "text", "raw_text")
                return {"source_id": hit[0], "cues": [dict(zip(keys, r)) for r in rows]}

        try:
            if data is None:
                data = extract(video, int(req.locator), req.codec)
            fps = None
            if req.codec in ("sub", "microdvd"):  # frame-based: needs the video's frame rate
                fps = next((s["fps"] for s in probe(video).get("streams", []) if s["type"] == "video" and s["fps"]), None)
            cues = parse(data, **({"fps": fps} if fps else {}))
        except (RuntimeError, ValueError) as e:
            raise HTTPException(422, f"Can't read these subtitles: {e}") from None

        # ponytail: an edited external file gets a new source row; the old one stays for analyses that point at it.
        with session(db_path) as conn:
            source_id = conn.execute(
                "INSERT INTO subtitle_sources (media_id, kind, lang, locator, content_hash) VALUES (?, ?, ?, ?, ?)",
                (req.media_id, req.kind, req.lang, req.locator, content_hash),
            ).lastrowid
            conn.executemany(
                "INSERT INTO cues (source_id, idx, start_ms, end_ms, text, raw_text) VALUES (?, ?, ?, ?, ?, ?)",
                [(source_id, c["index"], c["start_ms"], c["end_ms"], c["text"], c["raw_text"]) for c in cues],
            )
        return {"source_id": source_id, "cues": cues}

    @app.post("/media/probe")
    def probe_media(req: OpenRequest):
        path = Path(req.path)
        if not path.is_file():
            raise HTTPException(404, f"No such file: {path}")
        return probe(path)

    def update_media(mid: str, column: str, value: int):
        with session(db_path) as conn:
            updated = conn.execute(f"UPDATE media SET {column} = ? WHERE id = ?", (value, mid)).rowcount
        if not updated:
            raise HTTPException(404, "Unknown media id")
        return {"ok": True}

    @app.put("/media/{mid}/position")
    def save_position(mid: str, body: Position):
        return update_media(mid, "last_position_ms", body.position_ms)

    @app.put("/media/{mid}/offset")
    def save_offset(mid: str, body: Offset):
        """Subtitle sync offset; cue times themselves are never rewritten."""
        return update_media(mid, "subtitle_offset_ms", body.offset_ms)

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
