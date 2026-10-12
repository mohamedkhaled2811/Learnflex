import json
from concurrent.futures import ThreadPoolExecutor

from llm_trace import JsonlLLMTraceSink


def test_disabled_sink_does_not_create_file(tmp_path):
    path = tmp_path / "logs" / "llm-trace.log"
    sink = JsonlLLMTraceSink(path)
    try:
        sink.emit({"event": "request_started", "prompt": "private text"})
        sink.flush()
        assert not path.exists()
    finally:
        sink.close()


def test_enabled_sink_writes_json_lines(tmp_path):
    path = tmp_path / "logs" / "llm-trace.log"
    sink = JsonlLLMTraceSink(path, enabled=True)
    event = {"event": "request_finished", "request_id": "r-1", "output": "hello"}
    try:
        sink.emit(event)
        sink.flush()
        assert [json.loads(line) for line in path.read_text(encoding="utf-8").splitlines()] == [event]
    finally:
        sink.close()


def test_concurrent_events_remain_valid_individual_json_lines(tmp_path):
    path = tmp_path / "llm-trace.log"
    sink = JsonlLLMTraceSink(path, enabled=True)
    try:
        with ThreadPoolExecutor(max_workers=8) as executor:
            list(executor.map(lambda number: sink.emit({"number": number}), range(200)))
        sink.flush()

        events = [json.loads(line) for line in path.read_text(encoding="utf-8").splitlines()]
        assert sorted(event["number"] for event in events) == list(range(200))
    finally:
        sink.close()


def test_enabled_sink_rotates_old_records(tmp_path):
    path = tmp_path / "llm-trace.log"
    sink = JsonlLLMTraceSink(path, enabled=True, max_bytes=100, backup_count=2)
    try:
        for number in range(10):
            sink.emit({"number": number, "payload": "x" * 30})
        sink.flush()

        assert path.exists()
        assert path.with_suffix(".log.1").exists()
        assert path.with_suffix(".log.2").exists()
        current = [json.loads(line) for line in path.read_text(encoding="utf-8").splitlines()]
        assert current[-1]["number"] == 9
    finally:
        sink.close()


def test_sink_write_errors_do_not_escape_emit(tmp_path, caplog):
    parent = tmp_path / "not-a-directory"
    parent.write_text("file", encoding="utf-8")
    sink = JsonlLLMTraceSink(parent / "llm-trace.log", enabled=True)
    try:
        sink.emit({"event": "request_started", "prompt": "secret"})
        sink.flush()
        assert "LLM trace write failed" in caplog.text
        assert "secret" not in caplog.text
    finally:
        sink.close()
