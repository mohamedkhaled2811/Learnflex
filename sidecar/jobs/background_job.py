"""Long-running work (deck building, speech recognition) and the SSE streams that report on it.

Events are dicts with a "type": "progress" (the latest is kept for late listeners), job-specific
ones, and one final {"type": "status", "status": "done" | "failed" | "cancelled", "error"?}.
"""

import asyncio
import json
import logging

from fastapi.responses import StreamingResponse

log = logging.getLogger(__name__)


class BackgroundJob:
    """An asyncio task plus whoever is listening to its events."""

    def __init__(self, name: str):
        self.name = name
        self.listeners: set[asyncio.Queue] = set()
        self.last: dict | None = None  # latest progress event, for someone who connects late
        self.task: asyncio.Task | None = None
        self.final: dict = {}  # extra fields for the final status event

    def publish(self, event: dict):
        if event["type"] == "progress":
            self.last = event
        for q in self.listeners:
            q.put_nowait(event)

    def start(self, work, on_end=None):
        """Run `work(publish)` as a task. `on_end(status)` runs (awaited if async) before the final event."""

        async def run():
            status, error = "done", None
            try:
                await work(self.publish)
            except asyncio.CancelledError:
                status = "cancelled"
            except Exception as e:  # stop, keep what's saved
                log.exception("%s failed", self.name)
                status, error = "failed", str(e)
            finally:
                if on_end:
                    result = on_end(status)
                    if asyncio.iscoroutine(result):
                        await result
                self.publish({"type": "status", "status": status, **({"error": error} if error else {}), **self.final})

        self.task = asyncio.create_task(run())
        return self.task


def sse(event: dict) -> str:
    return f"data: {json.dumps(event, ensure_ascii=False)}\n\n"


def event_stream(job: BackgroundJob | None, idle: dict) -> StreamingResponse:
    """SSE for a job: its latest progress at once, then every event up to the final status.
    With no job running, just `idle` (the stored state) and the end."""
    queue: asyncio.Queue = asyncio.Queue()
    if job:
        job.listeners.add(queue)

    async def events():
        try:
            if job is None:
                yield sse(idle)
                return
            if job.last:
                yield sse(job.last)
            while True:
                event = await queue.get()
                yield sse(event)
                if event["type"] == "status":
                    return
        finally:
            if job:
                job.listeners.discard(queue)

    return StreamingResponse(events(), media_type="text/event-stream")
