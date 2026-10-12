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
