"""A client for any OpenAI-compatible chat server: Ollama, LM Studio, OpenAI, …

JSON replies try three modes in turn: `json_schema`, `json_object`, then the schema in the prompt.
A server that rejects a mode (HTTP 400/422) drops to the next one for good.
A reply that fails the schema is sent back with the error, up to 2 times.

A reasoning model can spend thousands of tokens thinking before it answers a small JSON question —
2635 tokens for eight short cards in the trace that motivated this, 56 s on a local server. When
`reasoning_off` is set the request asks the server to skip that; a server that refuses the fields is
asked again without them rather than being pushed down a JSON mode.
"""

import asyncio
import json
import logging
import time
import uuid
from dataclasses import dataclass, field
from datetime import datetime, timezone
from urllib.parse import urlsplit

import httpx2 as httpx
import jsonschema

from llm_trace import LLMTraceSink, NULL_LLM_TRACE_SINK

MODES = ("json_schema", "json_object", "plain")
# The two spellings local servers use to skip a reasoning model's thinking. An unknown field is ignored
# by llama.cpp, LM Studio and Ollama, so sending both covers whichever one the server reads.
NO_THINKING = {"reasoning_effort": "none", "chat_template_kwargs": {"enable_thinking": False}}
RETRY_STATUS = {429, 500, 502, 503, 504}
BACKOFF = (1, 2, 4)  # seconds before each retry on 429/5xx
FIX_TRIES = 2
log = logging.getLogger(__name__)


class LLMError(Exception):
    """The server can't be reached, timed out, or answered with an error."""


class InvalidOutput(LLMError):
    """The reply still didn't match the schema after the retries."""


@dataclass
class _TraceOperation:
    """One logical request, spanning its HTTP retries and JSON repair attempts.

    `caller` and `extra` say who asked and about what (deck, source, cue), so future traces can tell
    an analysis batch from a clicked-word card, a settings test or a batch fallback.
    """

    operation_id: str
    caller: str | None = None
    extra: dict = field(default_factory=dict)
    attempt: int = 0
    request_id: str | None = None


def _timestamp() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")


def _model_output(response_body: str) -> object | None:
    try:
        response = json.loads(response_body)
        choice = response.get("choices", [])[0]
        if "message" in choice:
            return choice["message"].get("content")
        if "delta" in choice:
            return choice["delta"].get("content")
    except (IndexError, KeyError, TypeError, ValueError):
        pass
    return None


def first_json_object(text: str) -> dict:
    """The first {...} in a reply, ignoring prose or ``` fences around it."""
    start = text.find("{")
    if start < 0:
        raise ValueError("no JSON object in the reply")
    obj, _ = json.JSONDecoder().raw_decode(text[start:])
    return obj


class LLMClient:
    def __init__(
        self,
        base_url: str,
        model: str,
        api_key: str = "",
        temperature: float = 0.2,
        timeout: float = 120,
        mode: str = "json_schema",
        reasoning_off: bool = False,
        transport: httpx.AsyncBaseTransport | None = None,
        sleep=asyncio.sleep,
        trace_sink: LLMTraceSink | None = None,
        context: dict | None = None,
    ):
        self.model = model
        self.temperature = temperature
        self.mode = mode
        self.reasoning_off = reasoning_off
        self._sleep = sleep
        self._trace_sink = trace_sink or NULL_LLM_TRACE_SINK
        # Fields added to every trace event this client emits (sidecar instance, purpose).
        self.context = dict(context or {})
        self._http = httpx.AsyncClient(
            base_url=base_url.rstrip("/") + "/",
            # Ollama ignores the key, but some clients and proxies want one.
            headers={"Authorization": f"Bearer {api_key or 'none'}"},
            timeout=timeout,
            transport=transport,
        )

    async def aclose(self):
        await self._http.aclose()

    def _new_trace_operation(self, caller: str | None = None, **extra) -> _TraceOperation:
        return _TraceOperation(str(uuid.uuid4()), caller, extra)

    def _trace(self, event: dict) -> None:
        if not self._trace_sink.enabled:
            return
        # An explicit caller overrides the client's own; a missing one leaves the client's in place.
        if event.get("caller") is None:
            event = {key: value for key, value in event.items() if key != "caller"}
        try:
            self._trace_sink.emit({**self.context, **event})
        except Exception as error:
            log.warning("LLM trace write failed (%s)", type(error).__name__)

    def _provider_origin(self) -> str:
        parts = urlsplit(str(self._http.base_url))
        host = parts.hostname or ""
        if ":" in host:
            host = f"[{host}]"
        try:
            port = f":{parts.port}" if parts.port is not None else ""
        except ValueError:
            port = ""
        return f"{parts.scheme}://{host}{port}"

    def _trace_started(
        self,
        method: str,
        path: str,
        request: object,
        operation: _TraceOperation,
    ) -> str | None:
        if not self._trace_sink.enabled:
            return None
        operation.attempt += 1
        request_id = str(uuid.uuid4())
        operation.request_id = request_id
        self._trace(
            {
                "event": "request_started",
                "timestamp": _timestamp(),
                "operation_id": operation.operation_id,
                "request_id": request_id,
                "attempt": operation.attempt,
                "caller": operation.caller,
                **operation.extra,
                "model": self.model,
                "provider": self._provider_origin(),
                "method": method,
                "path": path,
                "request": request,
            }
        )
        return request_id

    def _trace_finished(
        self,
        *,
        operation: _TraceOperation,
        request_id: str | None,
        started: float,
        status_code: int | None = None,
        response_body: str | None = None,
        model_output: object | None = None,
        retrying: bool = False,
        error: BaseException | None = None,
    ) -> None:
        if request_id is None or not self._trace_sink.enabled:
            return
        event = {
            "event": "request_failed" if error or (status_code is not None and status_code >= 400) else "request_finished",
            "timestamp": _timestamp(),
            "operation_id": operation.operation_id,
            "request_id": request_id,
            "attempt": operation.attempt,
            "caller": operation.caller,
            **operation.extra,
            "elapsed_ms": round((time.perf_counter() - started) * 1000, 2),
            "status_code": status_code,
            "retrying": retrying,
            "response_body": response_body,
            "model_output": model_output,
        }
        if error is not None:
            event["error_type"] = type(error).__name__
            # Error strings can include a full URL; keep only the safe exception type.
        self._trace(event)

    def _trace_operation_failed(
        self,
        operation: _TraceOperation,
        stage: str,
        error: BaseException,
    ) -> None:
        if operation.request_id is None:
            return
        self._trace(
            {
                "event": "operation_failed",
                "timestamp": _timestamp(),
                "operation_id": operation.operation_id,
                "request_id": operation.request_id,
                "attempt": operation.attempt,
                "caller": operation.caller,
                **operation.extra,
                "stage": stage,
                "error_type": type(error).__name__,
                "error_message": str(error),
            }
        )

    async def _send(
        self,
        method: str,
        path: str,
        *,
        trace_operation: _TraceOperation | None = None,
        **kw,
    ) -> httpx.Response:
        """One request, retried with backoff on 429/5xx; network failures become LLMError."""
        operation = trace_operation or self._new_trace_operation()
        for delay in (*BACKOFF, None):
            request_id = self._trace_started(method, path, kw.get("json"), operation)
            started = time.perf_counter()
            try:
                r = await self._http.request(method, path, **kw)
            except httpx.TimeoutException as e:
                self._trace_finished(
                    operation=operation,
                    request_id=request_id,
                    started=started,
                    error=e,
                )
                raise LLMError(
                    f"No response during {method} {path} from {self._http.base_url} "
                    f"({type(e).__name__}) in {self._http.timeout.read:.0f} s"
                ) from None
            except httpx.TransportError as e:
                self._trace_finished(
                    operation=operation,
                    request_id=request_id,
                    started=started,
                    error=e,
                )
                raise LLMError(f"Can't reach {self._http.base_url}: {e}") from None
            retrying = r.status_code in RETRY_STATUS and delay is not None
            response_body = r.text if request_id is not None and self._trace_sink.enabled else None
            self._trace_finished(
                operation=operation,
                request_id=request_id,
                started=started,
                status_code=r.status_code,
                response_body=response_body,
                model_output=_model_output(response_body) if response_body is not None else None,
                retrying=retrying,
            )
            if not retrying:
                break
            await self._sleep(delay)
        r.raise_for_status()
        return r

    async def _post(self, body: dict, trace_operation: _TraceOperation) -> dict:
        response = await self._send(
            "POST", "chat/completions", json=body, trace_operation=trace_operation
        )
        try:
            return response.json()
        except ValueError as error:
            self._trace_operation_failed(trace_operation, "response_json", error)
            raise

    async def models(self, caller: str | None = None, **extra) -> list[str]:
        """Model ids the server offers (`GET /models`)."""
        trace_operation = self._new_trace_operation(caller, **extra)
        try:
            r = await self._send("GET", "models", trace_operation=trace_operation)
        except httpx.HTTPStatusError as e:
            raise LLMError(f"{e.response.status_code}: {e.response.text[:300]}") from None
        try:
            return sorted(m["id"] for m in r.json().get("data", []))
        except (KeyError, TypeError, ValueError) as error:
            self._trace_operation_failed(trace_operation, "models_response_json", error)
            raise

    def _body(self, messages: list[dict], schema: dict, name: str) -> dict:
        body = {"model": self.model, "messages": messages, "temperature": self.temperature}
        if self.reasoning_off:
            body.update(NO_THINKING)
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

    async def stream(self, messages: list[dict], caller: str | None = None, **extra):
        """Chat reply as text pieces while the model writes them (`stream: true`)."""
        # ponytail: no 429/5xx backoff here; a failed chat shows its error and the learner asks again.
        body = {"model": self.model, "messages": messages, "temperature": self.temperature, "stream": True}
        if self.reasoning_off:
            body.update(NO_THINKING)
        operation = self._new_trace_operation(caller, **extra)
        request_id = self._trace_started("POST", "chat/completions", body, operation)
        started = time.perf_counter()
        output: list[str] = []
        try:
            async with self._http.stream("POST", "chat/completions", json=body) as r:
                if r.status_code != 200:
                    await r.aread()
                    response_body = r.text if request_id is not None and self._trace_sink.enabled else None
                    self._trace_finished(
                        operation=operation,
                        request_id=request_id,
                        started=started,
                        status_code=r.status_code,
                        response_body=response_body,
                    )
                    raise LLMError(f"{r.status_code}: {r.text[:300]}")
                async for line in r.aiter_lines():
                    data = line.removeprefix("data:").strip()
                    if not line.startswith("data:") or not data:
                        continue
                    if data == "[DONE]":
                        break
                    piece = json.loads(data)["choices"][0].get("delta", {}).get("content")
                    if piece:
                        output.append(piece)
                        yield piece
            self._trace_finished(
                operation=operation,
                request_id=request_id,
                started=started,
                status_code=200,
                model_output="".join(output),
            )
        except httpx.TimeoutException as e:
            self._trace_finished(
                operation=operation,
                request_id=request_id,
                started=started,
                model_output="".join(output),
                error=e,
            )
            raise LLMError(
                f"No response during POST chat/completions from {self._http.base_url} "
                f"({type(e).__name__}) in {self._http.timeout.read:.0f} s"
            ) from None
        except httpx.TransportError as e:
            self._trace_finished(
                operation=operation,
                request_id=request_id,
                started=started,
                model_output="".join(output),
                error=e,
            )
            raise LLMError(f"Can't reach {self._http.base_url}: {e}") from None
        except LLMError:
            raise
        except Exception as e:
            self._trace_finished(
                operation=operation,
                request_id=request_id,
                started=started,
                model_output="".join(output),
                error=e,
            )
            raise

    async def json(self, messages: list[dict], schema: dict, name: str = "output",
                   caller: str | None = None, **extra) -> dict:
        """A reply that validates against `schema`, or InvalidOutput."""
        messages = list(messages)
        trace_operation = self._new_trace_operation(caller, **extra)
        for attempt in range(FIX_TRIES + 1):
            while True:
                try:
                    reply = await self._post(
                        self._body(messages, schema, name), trace_operation
                    )
                    break
                except httpx.HTTPStatusError as e:
                    rejected = e.response.status_code in (400, 422)
                    if not rejected:
                        raise LLMError(f"{e.response.status_code}: {e.response.text[:300]}") from None
                    if self.reasoning_off:
                        # A server that refuses the extra fields: ask again without them.
                        self.reasoning_off = False
                    elif self.mode != MODES[-1]:
                        self.mode = MODES[MODES.index(self.mode) + 1]
                    else:
                        raise LLMError(f"{e.response.status_code}: {e.response.text[:300]}") from None
            text = reply["choices"][0]["message"]["content"] or ""
            try:
                out = first_json_object(text)
                jsonschema.validate(out, schema)
                return out
            except (ValueError, jsonschema.ValidationError) as e:
                if trace_operation.request_id is not None:
                    self._trace(
                        {
                            "event": "model_output_rejected",
                            "timestamp": _timestamp(),
                            "operation_id": trace_operation.operation_id,
                            "request_id": trace_operation.request_id,
                            "attempt": trace_operation.attempt,
                            "caller": trace_operation.caller,
                            **trace_operation.extra,
                            "stage": "output_validation",
                            "error_type": type(e).__name__,
                            "error_message": str(e),
                        }
                    )
                error = e.message if isinstance(e, jsonschema.ValidationError) else str(e)
                if attempt == FIX_TRIES:
                    raise InvalidOutput(error) from None
                messages += [
                    {"role": "assistant", "content": text},
                    {"role": "user", "content": f"Your previous output was invalid: {error}. Return only valid JSON."},
                ]
