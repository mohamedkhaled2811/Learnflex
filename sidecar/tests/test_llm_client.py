"""The LLM client against a scripted OpenAI-compatible server (httpx MockTransport)."""

import asyncio
import json

import httpx2 as httpx
import pytest

from services.llm import InvalidOutput, LLMClient, LLMError

SCHEMA = {
    "type": "object",
    "required": ["word"],
    "properties": {"word": {"type": "string"}},
}
ASK = [{"role": "user", "content": "Give me a word."}]


class TraceSink:
    enabled = True
    path = None

    def __init__(self):
        self.events = []

    def emit(self, event):
        self.events.append(dict(event))

    def set_enabled(self, enabled):
        self.enabled = enabled

    def close(self):
        pass


def reply(content: str) -> httpx.Response:
    return httpx.Response(200, json={"choices": [{"message": {"role": "assistant", "content": content}}]})


class Server:
    """Answers each request with the next scripted response and records what it was sent."""

    def __init__(self, *responses):
        self.responses = list(responses)
        self.bodies = []

    def __call__(self, request: httpx.Request) -> httpx.Response:
        assert request.url.path.endswith("/v1/chat/completions")
        self.bodies.append(json.loads(request.content))
        return self.responses.pop(0)


def run(server, **kw):
    sleeps = []

    async def sleep(s):
        sleeps.append(s)

    async def go():
        llm = LLMClient("http://llm.test/v1", "m", transport=httpx.MockTransport(server), sleep=sleep, **kw)
        try:
            return await llm.json(ASK, SCHEMA), llm.mode
        finally:
            await llm.aclose()

    return asyncio.run(go()), sleeps


def test_json_schema_mode_sends_the_schema():
    server = Server(reply('{"word": "pulled"}'))
    (out, mode), _ = run(server)
    assert out == {"word": "pulled"} and mode == "json_schema"
    fmt = server.bodies[0]["response_format"]
    assert fmt["type"] == "json_schema" and fmt["json_schema"]["schema"] == SCHEMA


def test_rejected_json_schema_falls_back_to_json_object():
    server = Server(httpx.Response(400, text="response_format not supported"), reply('{"word": "x"}'))
    (out, mode), _ = run(server)
    assert mode == "json_object"
    assert server.bodies[1]["response_format"] == {"type": "json_object"}
    assert "JSON schema" in server.bodies[1]["messages"][-1]["content"]


def test_plain_mode_extracts_json_from_prose_and_fences():
    server = Server(
        httpx.Response(400),
        httpx.Response(422),
        reply('Sure! Here it is:\n```json\n{"word": "off", "extra": 1}\n```'),
    )
    (out, mode), _ = run(server)
    assert mode == "plain" and out["word"] == "off"
    assert "response_format" not in server.bodies[2]


def test_invalid_output_is_sent_back_with_the_error():
    server = Server(reply('{"wrod": "typo"}'), reply('{"word": "fixed"}'))
    (out, _), _ = run(server)
    assert out == {"word": "fixed"}
    retry = server.bodies[1]["messages"]
    assert retry[-2] == {"role": "assistant", "content": '{"wrod": "typo"}'}
    assert retry[-1]["content"].startswith("Your previous output was invalid: 'word' is a required property")


def test_gives_up_after_two_fix_ups():
    server = Server(reply("no json"), reply("[1]"), reply('{"word": 3}'))
    with pytest.raises(InvalidOutput):
        run(server)
    assert server.responses == []  # exactly 3 calls


def test_backs_off_on_429_and_5xx():
    server = Server(httpx.Response(429), httpx.Response(503), reply('{"word": "ok"}'))
    (out, _), sleeps = run(server)
    assert out == {"word": "ok"} and sleeps == [1, 2]


def test_stops_after_three_retries():
    server = Server(*[httpx.Response(500)] * 4)
    with pytest.raises(LLMError):
        run(server)
    assert server.responses == []


def test_auth_error_is_not_retried_or_downgraded():
    server = Server(httpx.Response(401, text="bad key"))
    with pytest.raises(LLMError, match="401"):
        run(server)


def test_unreachable_server_is_an_llm_error():
    def refuse(request):
        raise httpx.ConnectError("connection refused")

    with pytest.raises(LLMError, match="Can't reach"):
        run(refuse)


def test_timeout_identifies_the_upstream_request_and_timeout_kind():
    def time_out(request):
        raise httpx.ReadTimeout("late response", request=request)

    with pytest.raises(LLMError, match=r"POST chat/completions.*ReadTimeout"):
        run(time_out)


def test_trace_records_exact_request_and_model_output():
    sink = TraceSink()
    server = Server(reply('{"word": "pulled"}'))
    run(server, trace_sink=sink)

    started, finished = sink.events
    assert started["event"] == "request_started"
    assert started["request"]["messages"] == ASK
    assert started["request"]["response_format"]["json_schema"]["schema"] == SCHEMA
    assert finished["event"] == "request_finished"
    assert finished["request_id"] == started["request_id"]
    assert finished["model_output"] == '{"word": "pulled"}'
    assert finished["elapsed_ms"] >= 0


def test_trace_never_records_request_headers_or_url_credentials():
    sink = TraceSink()

    async def go():
        llm = LLMClient(
            "https://user:url-secret@llm.test/v1?token=url-query-secret",
            "m",
            api_key="header-secret",
            transport=httpx.MockTransport(lambda _: reply('{"word": "ok"}')),
            trace_sink=sink,
        )
        try:
            return await llm.json(ASK, SCHEMA)
        finally:
            await llm.aclose()

    asyncio.run(go())
    log_text = json.dumps(sink.events)
    assert "header-secret" not in log_text
    assert "url-secret" not in log_text
    assert "url-query-secret" not in log_text
    assert "Authorization" not in log_text


def test_trace_sink_errors_do_not_change_llm_result():
    class FailingSink(TraceSink):
        def emit(self, event):
            raise OSError("disk full")

    result, _ = run(Server(reply('{"word": "ok"}')), trace_sink=FailingSink())
    assert result[0] == {"word": "ok"}


def test_model_listing_is_traced_without_a_prompt():
    sink = TraceSink()

    def list_models(request):
        return httpx.Response(200, json={"data": [{"id": "model-a"}]})

    async def go():
        llm = LLMClient(
            "http://llm.test/v1",
            "",
            transport=httpx.MockTransport(list_models),
            trace_sink=sink,
        )
        try:
            return await llm.models()
        finally:
            await llm.aclose()

    assert asyncio.run(go()) == ["model-a"]
    started, finished = sink.events
    assert started["method"] == "GET"
    assert started["path"] == "models"
    assert started["request"] is None
    assert '"model-a"' in finished["response_body"]


def test_retry_attempts_share_an_operation_id_and_keep_their_actual_responses():
    sink = TraceSink()
    server = Server(httpx.Response(503, text="busy"), reply('{"word": "ok"}'))
    run(server, trace_sink=sink)

    starts = [event for event in sink.events if event["event"] == "request_started"]
    finishes = [
        event for event in sink.events
        if event["event"] in {"request_finished", "request_failed"}
    ]
    assert [event["attempt"] for event in starts] == [1, 2]
    assert starts[0]["operation_id"] == starts[1]["operation_id"]
    assert finishes[0]["event"] == "request_failed"
    assert finishes[0]["status_code"] == 503
    assert finishes[0]["retrying"] is True
    assert finishes[1]["model_output"] == '{"word": "ok"}'


def test_json_repair_requests_share_operation_id_and_log_repair_prompt():
    sink = TraceSink()
    server = Server(reply('{"wrod": "typo"}'), reply('{"word": "fixed"}'))
    run(server, trace_sink=sink)

    starts = [event for event in sink.events if event["event"] == "request_started"]
    assert len(starts) == 2
    assert starts[0]["operation_id"] == starts[1]["operation_id"]
    assert "previous output was invalid" in starts[1]["request"]["messages"][-1]["content"]
    rejected = next(event for event in sink.events if event["event"] == "model_output_rejected")
    assert rejected["stage"] == "output_validation"


def test_trace_records_timeout_failure_without_provider_body():
    sink = TraceSink()

    def time_out(request):
        raise httpx.ReadTimeout("late response", request=request)

    with pytest.raises(LLMError):
        run(time_out, trace_sink=sink)

    started, failed = sink.events
    assert started["event"] == "request_started"
    assert failed["event"] == "request_failed"
    assert failed["request_id"] == started["request_id"]
    assert failed["error_type"] == "ReadTimeout"


def test_trace_records_response_parse_failure():
    sink = TraceSink()
    server = Server(httpx.Response(200, text="not json"))
    with pytest.raises(json.JSONDecodeError):
        run(server, trace_sink=sink)

    failure = next(event for event in sink.events if event["event"] == "operation_failed")
    assert failure["stage"] == "response_json"
    assert failure["request_id"] == sink.events[0]["request_id"]


def test_stream_trace_records_the_assembled_model_output():
    sink = TraceSink()
    pieces = ["hello", " world"]

    def stream_response(request):
        frames = b"".join(
            b'data: {"choices":[{"delta":{"content":"'
            + piece.encode()
            + b'"}}]}\n\n'
            for piece in pieces
        ) + b"data: [DONE]\n\n"
        return httpx.Response(200, content=frames)

    async def go():
        llm = LLMClient(
            "http://llm.test/v1",
            "m",
            transport=httpx.MockTransport(stream_response),
            trace_sink=sink,
        )
        try:
            return [piece async for piece in llm.stream(ASK)]
        finally:
            await llm.aclose()

    assert asyncio.run(go()) == pieces
    started, finished = sink.events
    assert started["request"]["stream"] is True
    assert finished["event"] == "request_finished"
    assert finished["model_output"] == "hello world"


def test_trace_events_carry_the_caller_and_correlation_fields():
    """Purpose and origin travel with every event, so a batch, a word card and a settings test differ."""
    sink = TraceSink()
    server = Server(reply('{"word": "ok"}'))
    run(server, trace_sink=sink,
        context={"instance_id": "sidecar-1", "caller": "analysis_batch", "deck_id": 7})

    for event in sink.events:
        assert event["instance_id"] == "sidecar-1"
        assert event["caller"] == "analysis_batch"
        assert event["deck_id"] == 7


def test_an_operation_caller_overrides_the_client_caller_and_keeps_its_own_fields():
    sink = TraceSink()
    server = Server(reply('{"word": "ok"}'))

    async def go():
        llm = LLMClient(
            "http://llm.test/v1",
            "m",
            transport=httpx.MockTransport(server),
            trace_sink=sink,
            context={"instance_id": "sidecar-1", "caller": "analysis_batch", "deck_id": 7},
        )
        try:
            return await llm.json(ASK, SCHEMA, caller="fallback", item_count=1)
        finally:
            await llm.aclose()

    asyncio.run(go())
    started = sink.events[0]
    assert started["caller"] == "fallback"  # the per-item retry, not the batch
    assert started["item_count"] == 1
    assert started["instance_id"] == "sidecar-1" and started["deck_id"] == 7


def test_a_reasoning_model_is_asked_to_skip_its_thinking():
    """Left on, a local model writes thousands of thinking tokens before every small card batch."""
    server = Server(reply('{"word": "pulled"}'))
    run(server, reasoning_off=True)

    assert server.bodies[0]["reasoning_effort"] == "none"
    assert server.bodies[0]["chat_template_kwargs"] == {"enable_thinking": False}


def test_thinking_is_left_alone_by_default():
    server = Server(reply('{"word": "pulled"}'))
    run(server)

    assert "reasoning_effort" not in server.bodies[0]
    assert "chat_template_kwargs" not in server.bodies[0]


def test_a_server_that_refuses_the_thinking_fields_is_asked_again_without_them():
    """A rejected field must not push the client down a JSON mode for the rest of the client's life."""
    server = Server(httpx.Response(400, text="unrecognised argument chat_template_kwargs"),
                    reply('{"word": "pulled"}'))
    (out, mode), _ = run(server, reasoning_off=True)

    assert out == {"word": "pulled"} and mode == "json_schema"
    assert "reasoning_effort" not in server.bodies[1] and "chat_template_kwargs" not in server.bodies[1]
    assert "response_format" in server.bodies[1]  # still asking for the schema
