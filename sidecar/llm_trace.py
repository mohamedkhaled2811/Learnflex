"""Injectable, optional tracing for outbound LLM requests."""

from __future__ import annotations

import json
import logging
import queue
import threading
from pathlib import Path
from typing import Any, Mapping, Protocol


log = logging.getLogger(__name__)
_STOP = object()


class LLMTraceSink(Protocol):
    @property
    def enabled(self) -> bool: ...

    @property
    def path(self) -> Path | None: ...

    def emit(self, event: Mapping[str, Any]) -> None: ...

    def set_enabled(self, enabled: bool) -> None: ...

    def close(self) -> None: ...


class NullLLMTraceSink:
    """Disabled sink for callers that do not configure tracing."""

    @property
    def enabled(self) -> bool:
        return False

    @property
    def path(self) -> None:
        return None

    def emit(self, event: Mapping[str, Any]) -> None:
        return None

    def set_enabled(self, enabled: bool) -> None:
        return None

    def close(self) -> None:
        return None


class JsonlLLMTraceSink:
    """Append structured events to a rotating JSONL file on a worker thread."""

    def __init__(
        self,
        path: Path,
        *,
        enabled: bool = False,
        max_bytes: int = 10 * 1024 * 1024,
        backup_count: int = 3,
    ):
        if max_bytes <= 0:
            raise ValueError("max_bytes must be positive")
        if backup_count < 0:
            raise ValueError("backup_count cannot be negative")
        self._path = Path(path)
        self._enabled = enabled
        self._max_bytes = max_bytes
        self._backup_count = backup_count
        self._queue: queue.Queue[Mapping[str, Any] | object] = queue.Queue()
        self._lock = threading.Lock()
        self._worker: threading.Thread | None = None
        self._closed = False

    @property
    def enabled(self) -> bool:
        with self._lock:
            return self._enabled

    @property
    def path(self) -> Path:
        return self._path

    def set_enabled(self, enabled: bool) -> None:
        with self._lock:
            if not self._closed:
                self._enabled = enabled

    def emit(self, event: Mapping[str, Any]) -> None:
        with self._lock:
            if not self._enabled or self._closed:
                return
            if self._worker is None:
                self._worker = threading.Thread(
                    target=self._write_events,
                    name="llm-trace-writer",
                    daemon=True,
                )
                self._worker.start()
            try:
                self._queue.put_nowait(dict(event))
            except Exception as error:  # tracing must not affect the request
                log.warning("LLM trace write failed (%s)", type(error).__name__)

    def flush(self) -> None:
        """Wait for queued records to reach disk; primarily useful to tests."""
        worker = self._worker
        if worker is not None:
            self._queue.join()

    def close(self) -> None:
        with self._lock:
            if self._closed:
                return
            self._closed = True
            worker = self._worker
            if worker is not None:
                self._queue.put_nowait(_STOP)
        if worker is not None:
            worker.join()

    def _write_events(self) -> None:
        while True:
            event = self._queue.get()
            try:
                if event is _STOP:
                    return
                self._write_event(event)
            except Exception as error:  # a trace failure must not escape to an LLM call
                log.warning("LLM trace write failed (%s)", type(error).__name__)
            finally:
                self._queue.task_done()

    def _write_event(self, event: Mapping[str, Any]) -> None:
        line = json.dumps(event, ensure_ascii=False, separators=(",", ":")) + "\n"
        line_bytes = line.encode("utf-8")
        self._path.parent.mkdir(parents=True, exist_ok=True)
        if self._path.exists() and self._path.stat().st_size + len(line_bytes) > self._max_bytes:
            self._rotate()
        with self._path.open("a", encoding="utf-8", newline="\n") as trace_file:
            trace_file.write(line)

    def _rotate(self) -> None:
        if self._backup_count == 0:
            self._path.unlink(missing_ok=True)
            return
        for index in range(self._backup_count, 1, -1):
            old = Path(f"{self._path}.{index - 1}")
            new = Path(f"{self._path}.{index}")
            if old.exists():
                old.replace(new)
        if self._path.exists():
            self._path.replace(Path(f"{self._path}.1"))


NULL_LLM_TRACE_SINK = NullLLMTraceSink()
