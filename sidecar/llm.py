"""One client for any OpenAI-compatible Chat Completions endpoint (Ollama, LM Studio, OpenAI, …).

Structured output tries, in order: `json_schema`, `json_object`, plain text with the schema in
the prompt. A server that rejects a mode (HTTP 400/422) moves the client down one mode for good.
Every reply is checked with jsonschema; an invalid reply is sent back with the error, up to 2 times.
"""

import asyncio
import json

import httpx2 as httpx
import jsonschema

MODES = ("json_schema", "json_object", "plain")
RETRY_STATUS = {429, 500, 502, 503, 504}
BACKOFF = (1, 2, 4)  # seconds before each retry on 429/5xx
FIX_TRIES = 2


class LLMError(Exception):
    pass


class InvalidOutput(LLMError):
    """Still invalid after the fix-up retries; the caller skips the item and logs it."""


def first_json_object(text: str) -> dict:
    """The first {...} in a reply, ignoring prose or ``` fences around it."""
    start = text.find("{")
    if start < 0:
        raise ValueError("no JSON object in the reply")
    obj, _ = json.JSONDecoder().raw_decode(text[start:])
    return obj


class LLM:
    def __init__(
        self,
        base_url: str,
        model: str,
        api_key: str = "",
        temperature: float = 0.2,
        timeout: float = 120,
        mode: str = "json_schema",
        transport: httpx.AsyncBaseTransport | None = None,
        sleep=asyncio.sleep,
    ):
        self.model = model
        self.temperature = temperature
        self.mode = mode
        self._sleep = sleep
        self._http = httpx.AsyncClient(
            base_url=base_url.rstrip("/") + "/",
            # Ollama ignores the key, but some clients and proxies want one.
            headers={"Authorization": f"Bearer {api_key or 'none'}"},
            timeout=timeout,
            transport=transport,
        )

    async def aclose(self):
        await self._http.aclose()

    async def _send(self, method: str, path: str, **kw) -> httpx.Response:
        """One request, retried with backoff on 429/5xx; network failures become LLMError."""
        for delay in (*BACKOFF, None):
            try:
                r = await self._http.request(method, path, **kw)
            except httpx.TimeoutException:
                raise LLMError(f"No answer from {self._http.base_url} in {self._http.timeout.read:.0f} s") from None
            except httpx.TransportError as e:
                raise LLMError(f"Can't reach {self._http.base_url}: {e}") from None
            if r.status_code not in RETRY_STATUS or delay is None:
                break
            await self._sleep(delay)
        r.raise_for_status()
        return r

    async def _post(self, body: dict) -> dict:
        return (await self._send("POST", "chat/completions", json=body)).json()

    async def models(self) -> list[str]:
        """Model ids the server offers (`GET /models`)."""
        try:
            r = await self._send("GET", "models")
        except httpx.HTTPStatusError as e:
            raise LLMError(f"{e.response.status_code}: {e.response.text[:300]}") from None
        return sorted(m["id"] for m in r.json().get("data", []))

    def _body(self, messages: list[dict], schema: dict, name: str) -> dict:
        body = {"model": self.model, "messages": messages, "temperature": self.temperature}
        if self.mode == "json_schema":
            body["response_format"] = {
                "type": "json_schema",
                "json_schema": {"name": name, "schema": schema, "strict": False},
            }
        else:
            hint = f"Return only one JSON object that matches this JSON schema:\n{json.dumps(schema)}"
            body["messages"] = [*messages, {"role": "system", "content": hint}]
            if self.mode == "json_object":
                body["response_format"] = {"type": "json_object"}
        return body

    async def stream(self, messages: list[dict]):
        """Chat reply as text pieces while the model writes them (`stream: true`)."""
        # ponytail: no 429/5xx backoff here; a failed chat shows its error and the learner asks again.
        body = {"model": self.model, "messages": messages, "temperature": self.temperature, "stream": True}
        try:
            async with self._http.stream("POST", "chat/completions", json=body) as r:
                if r.status_code != 200:
                    await r.aread()
                    raise LLMError(f"{r.status_code}: {r.text[:300]}")
                async for line in r.aiter_lines():
                    data = line.removeprefix("data:").strip()
                    if not line.startswith("data:") or not data:
                        continue
                    if data == "[DONE]":
                        return
                    piece = json.loads(data)["choices"][0].get("delta", {}).get("content")
                    if piece:
                        yield piece
        except httpx.TimeoutException:
            raise LLMError(f"No answer from {self._http.base_url} in {self._http.timeout.read:.0f} s") from None
        except httpx.TransportError as e:
            raise LLMError(f"Can't reach {self._http.base_url}: {e}") from None

    async def json(self, messages: list[dict], schema: dict, name: str = "output") -> dict:
        """A reply that validates against `schema`, or InvalidOutput."""
        messages = list(messages)
        for attempt in range(FIX_TRIES + 1):
            while True:
                try:
                    reply = await self._post(self._body(messages, schema, name))
                    break
                except httpx.HTTPStatusError as e:
                    rejected = e.response.status_code in (400, 422)
                    if not rejected or self.mode == MODES[-1]:
                        raise LLMError(f"{e.response.status_code}: {e.response.text[:300]}") from None
                    self.mode = MODES[MODES.index(self.mode) + 1]
            text = reply["choices"][0]["message"]["content"] or ""
            try:
                out = first_json_object(text)
                jsonschema.validate(out, schema)
                return out
            except (ValueError, jsonschema.ValidationError) as e:
                error = e.message if isinstance(e, jsonschema.ValidationError) else str(e)
                if attempt == FIX_TRIES:
                    raise InvalidOutput(error) from None
                messages += [
                    {"role": "assistant", "content": text},
                    {"role": "user", "content": f"Your previous output was invalid: {error}. Return only valid JSON."},
                ]
