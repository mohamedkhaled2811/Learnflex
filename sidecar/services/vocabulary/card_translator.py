"""Writes the text of word cards with the LLM: translation, meaning in context, explanation, example, IPA.

The model gets card requests, {"id", "term", "line", "prev", "next"}, and answers one card per id.
"""

import json
import logging

from services.learner import Learner
from services.llm import InvalidOutput, LLMClient
from services.prompts import load_schema, render_prompt

SCHEMA = load_schema("card_translator")
CARD_FIELDS = ("translation", "meaning_in_context", "explanation", "example", "ipa", "register", "difficulty")

BATCH_MAX = 25
SINGLE_TRIES = 2
REPLY_TOKENS_PER_CARD = 250  # room left for each card in the reply (Arabic fields run long)

log = logging.getLogger(__name__)


def card_request(request_id: str, term: str, cue_index: int, text_by_cue: dict[int, str]) -> dict:
    """What the model sees for one card: the term, its line, and the lines just before and after."""
    return {"id": request_id, "term": term, "line": text_by_cue[cue_index],
            "prev": text_by_cue.get(cue_index - 1, ""), "next": text_by_cue.get(cue_index + 1, "")}


def estimate_tokens(text: str) -> int:
    """Characters ÷ 4 (SPEC › Context budget)."""
    return len(text) // 4 + 1


class CardTranslator:
    def __init__(self, llm: LLMClient, learner: Learner, context_length: int = 8192):
        self.llm = llm
        self.context_length = context_length
        self.system_prompt = render_prompt("card_translator", learner)

    def batches(self, requests: list[dict], first_size: int = BATCH_MAX) -> list[list[dict]]:
        """Groups of up to 25 that fit in the context with their replies. The first holds at most `first_size`."""
        budget = self.context_length - estimate_tokens(self.system_prompt)
        out, batch, used, size = [], [], 0, first_size
        for request in requests:
            cost = estimate_tokens(json.dumps(request, ensure_ascii=False)) + REPLY_TOKENS_PER_CARD
            if batch and (len(batch) == size or used + cost > budget):
                out.append(batch)
                batch, used, size = [], 0, BATCH_MAX
            batch.append(request)
            used += cost
        if batch:
            out.append(batch)
        return out

    async def translate_batch(self, batch: list[dict]) -> dict[str, dict | None]:
        """Cards by request id. None: the model says a learner at this level knows it (`keep: false`).
        Ids missing from the result failed even when asked alone.

        Only bad model output (`InvalidOutput`) is retried item by item, twice at most — a batch that
        replied but left ids out, or a reply that never matched the schema. A transport or server failure
        (timeout, unreachable, HTTP error) is raised: asking a stalled server for the same cards one at a
        time multiplies the work instead of helping, and the next run resumes from the saved rows.
        """
        ids = {r["id"] for r in batch}
        cards: dict[str, dict] = {}
        try:
            reply = await self._ask(batch)
            cards = {c["id"]: c for c in reply if c["id"] in ids}
        except InvalidOutput as e:
            log.warning("batch of %d cards had invalid output (%s); asking one by one", len(batch), e)
        for request in batch:
            if request["id"] in cards:
                continue
            for attempt in range(1, SINGLE_TRIES + 1):
                try:
                    cards[request["id"]] = await self.translate_one(request, caller="fallback")
                    break
                except InvalidOutput as e:
                    log.warning("card %s %r, attempt %d failed: %s", request["id"], request["term"], attempt, e)
            else:
                log.error("card %s %r skipped", request["id"], request["term"])
        return {i: (c if c["keep"] else None) for i, c in cards.items()}

    async def translate_one(self, request: dict, caller: str | None = None) -> dict:
        """One card, `keep` ignored: the learner asked for it."""
        card = next((c for c in await self._ask([request], caller=caller) if c["id"] == request["id"]), None)
        if card is None:
            raise InvalidOutput(f"The model returned no card for {request['term']!r}")
        return card

    async def _ask(self, requests: list[dict], caller: str | None = None) -> list[dict]:
        messages = [{"role": "system", "content": self.system_prompt},
                    {"role": "user", "content": json.dumps(requests, ensure_ascii=False)}]
        return (await self.llm.json(messages, SCHEMA, "cards", caller=caller,
                                    item_count=len(requests)))["items"]
