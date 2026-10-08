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
from fastapi import Body, Depends, FastAPI, Header, HTTPException
from fastapi.responses import StreamingResponse
from typing import Literal

from pydantic import BaseModel

import cards
import chat
import settings
from db import migrate, session
from llm import LLM, LLMError
from media import media_id, probe, subtitle_sources
from subtitles import extract, parse


class OpenRequest(BaseModel):
    path: str


class Position(BaseModel):
    position_ms: int


class Offset(BaseModel):
    offset_ms: int


class LLMTest(BaseModel):
    base_url: str
    api_key: str | None = None  # None: use the key stored for this base URL
    model: str = ""


class Ask(BaseModel):
    media_id: str
    source_id: int | None = None  # None: no subtitles loaded, so no transcript
    position_ms: int  # cue time: playback position minus the subtitle offset
    question: str
    selection: str | None = None


class SingleCard(BaseModel):
    source_id: int
    cue_index: int
    term: str


PING_SCHEMA = {"type": "object", "required": ["ok"], "properties": {"ok": {"type": "boolean"}}}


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
        streams = probe(path).get("streams", [])
        return {
            "media_id": mid,
            "title": title,
            "last_position_ms": position,
            "subtitle_offset_ms": offset,
            "subtitle_sources": subtitle_sources(path, streams),
            # The app turns the picture itself; libmpv 0.34 crashes rotating on the CPU path.
            "rotate": next((s["rotate"] for s in streams if s["type"] == "video"), 0),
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

    def settings_view(conn) -> dict:
        s = settings.load(conn)
        # The key itself never leaves the sidecar.
        return {**s, "api_key_set": bool(settings.api_key(s["base_url"])), "remote": settings.is_remote(s["base_url"])}

    @app.get("/settings")
    def get_settings():
        with session(db_path) as conn:
            return settings_view(conn)

    @app.put("/settings")
    def put_settings(body: dict = Body(...)):
        """Partial update. `api_key` goes to the OS keychain for the (new) base URL; "" removes it."""
        key = body.pop("api_key", None)
        with session(db_path) as conn:
            try:
                settings.save(conn, body)
            except ValueError as e:
                raise HTTPException(422, str(e)) from None
            if key is not None:
                settings.set_api_key(settings.load(conn)["base_url"], key)
            return settings_view(conn)

    @app.post("/llm/test")
    async def test_llm(req: LLMTest):
        """List the server's models; with a model, also find which JSON mode it supports and store it."""
        key = settings.api_key(req.base_url) if req.api_key is None else req.api_key
        llm = LLM(req.base_url, req.model, api_key=key, timeout=60)
        try:
            models = await llm.models()
            if not req.model:
                return {"ok": True, "models": models}
            if req.model not in models:
                return {
                    "ok": False,
                    "models": models,
                    "error": f"{req.model} isn't available on this server.",
                    "hint": f"ollama pull {req.model}" if ":11434" in req.base_url else None,
                }
            await llm.json([{"role": "user", "content": 'Reply with {"ok": true}.'}], PING_SCHEMA, "ping")
            with session(db_path) as conn:
                settings.save_mode(conn, req.base_url, req.model, llm.mode)
            return {"ok": True, "models": models, "mode": llm.mode}
        except LLMError as e:
            return {"ok": False, "error": str(e)}
        finally:
            await llm.aclose()

    @app.post("/cards/single")
    async def single_card(req: SingleCard):
        """A card for one term in one line, made on demand when the learner clicks a word."""
        with session(db_path) as conn:
            try:
                item = cards.item_for(conn, req.source_id, req.cue_index, req.term)
                llm = settings.make_llm(conn, "analysis")
            except KeyError as e:
                raise HTTPException(404, str(e)) from None
            except ValueError as e:  # no model chosen yet
                raise HTTPException(409, str(e)) from None
        try:
            return await cards.single_card(llm, item)
        except LLMError as e:
            raise HTTPException(502, str(e)) from None
        finally:
            await llm.aclose()

    @app.post("/chat")
    async def ask(req: Ask):
        """Streams the answer as SSE `{"delta"}` events, then `{"done"}` or `{"error"}`.
        Both messages are stored with the file and position, so follow-ups keep context."""
        profile = cards.DEFAULT_PROFILE
        now = int(time.time() * 1000)
        with session(db_path) as conn:
            row = conn.execute("SELECT title FROM media WHERE id = ?", (req.media_id,)).fetchone()
            if row is None:
                raise HTTPException(404, "Unknown media id")
            try:
                llm = settings.make_llm(conn, "chat")
            except ValueError as e:
                raise HTTPException(409, str(e)) from None
            cues = [
                {"start_ms": start, "text": text}
                for start, text in conn.execute(
                    "SELECT start_ms, text FROM cues WHERE source_id = ? AND start_ms <= ? ORDER BY idx",
                    (req.source_id, req.position_ms),
                )
            ]
            history = [
                {"role": r, "content": c}
                for r, c in reversed(conn.execute(
                    "SELECT role, content FROM chat_messages WHERE profile_id = ? AND media_id = ?"
                    " ORDER BY id DESC LIMIT ?",
                    (cards.profile_id(conn), req.media_id, chat.HISTORY),
                ).fetchall())
            ]
            messages = chat.build_messages(
                cues, req.position_ms, row[0] or "", req.question, profile, history, req.selection
            )
            asked = f"Selected: {req.selection}\n\n{req.question}" if req.selection else req.question
            conn.execute(
                "INSERT INTO chat_messages (profile_id, media_id, position_ms, role, content, created_at)"
                " VALUES (?, ?, ?, 'user', ?, ?)",
                (cards.profile_id(conn), req.media_id, req.position_ms, asked, now),
            )

        async def events():
            answer = []
            try:
                async for piece in llm.stream(messages):
                    answer.append(piece)
                    yield f"data: {json.dumps({'delta': piece}, ensure_ascii=False)}\n\n"
            except LLMError as e:
                yield f"data: {json.dumps({'error': str(e)})}\n\n"
                return
            finally:
                await llm.aclose()
            with session(db_path) as conn:
                conn.execute(
                    "INSERT INTO chat_messages (profile_id, media_id, position_ms, role, content, created_at)"
                    " VALUES (?, ?, ?, 'assistant', ?, ?)",
                    (cards.profile_id(conn), req.media_id, req.position_ms, "".join(answer), int(time.time() * 1000)),
                )
            yield f"data: {json.dumps({'done': True})}\n\n"

        return StreamingResponse(events(), media_type="text/event-stream")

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
