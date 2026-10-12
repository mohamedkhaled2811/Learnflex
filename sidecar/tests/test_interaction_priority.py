"""A clicked word is answered while the deck is being built in the background.

A local provider serves one request at a time, so a batch in flight holds it for as long as it generates
and a click that arrives meanwhile waits behind it — two minutes against a slow local model, past the
read timeout. These tests drive a real build and a real click against a provider that records who asked
when, and keep the click open long enough to overlap a batch.
"""

import asyncio
import json

import pytest

from conftest import json_reply, mock_llm

BATCH_S = 0.05  # how long the fake provider spends on one deck request
CLICK_S = 0.10  # longer, so the click is still in flight when the batch ahead of it finishes
CUE = 2  # "What a scoundrel." in the shared fixture
TERM = "scoundrel"


class Provider:
    """The fake OpenAI-compatible server: answers every request, and records the order it answered in."""

    def __init__(self):
        self.answered = []  # ("batch" | "click", "start" | "end")
        self.batch_started = asyncio.Event()

    async def deck_request(self, request):
        return await self._answer(request, "batch", BATCH_S)

    async def clicked_card(self, request):
        return await self._answer(request, "click", CLICK_S)

    async def _answer(self, request, kind, delay):
        self.answered.append((kind, "start"))
        if kind == "batch":
            self.batch_started.set()
        await asyncio.sleep(delay)
        self.answered.append((kind, "end"))
        return json_reply(self._reply(request))

    @staticmethod
    def _reply(request) -> dict:
        system, user = (m["content"] for m in json.loads(request.content)["messages"][:2])
        if "Find idioms" in system:
            return {"items": []}
        return {"items": [{"id": r["id"], "term": r["term"], "lemma": r["term"], "type": "word",
                           "translation": "t", "meaning_in_context": "m", "explanation": "e",
                           "register": "neutral", "difficulty": "B2", "keep": True}
                          for r in json.loads(user)]}


@pytest.fixture
def provider():
    return Provider()


@pytest.fixture
def build_with(app, monkeypatch, provider):
    """The app's LLM clients: the click talks to the click handler, everything else to the deck handler."""

    def make_llm(purpose, **kw):
        return mock_llm(provider.clicked_card if kw.get("caller") == "word_card" else provider.deck_request)

    monkeypatch.setattr(app.state.settings, "make_llm", make_llm)
    return provider


def test_a_clicked_word_is_answered_without_waiting_for_the_deck(app, sessions, build_with):
    async def scenario():
        deck_id = (await app.state.decks.start(1))["deck_id"]
        job = app.state.decks.jobs[deck_id].task  # the background build, already running
        await asyncio.wait_for(build_with.batch_started.wait(), 5)

        card = await app.state.cards.card_for(1, CUE, TERM)
        assert card["term"] == TERM

        await asyncio.wait_for(job, 10)  # and the deck still finishes
        assert app.state.decks.cards(deck_id)["status"] == "done"

    asyncio.run(scenario())

    answered = build_with.answered
    click = answered.index(("click", "start"))
    end = answered.index(("click", "end"))
    assert ("batch", "start") not in answered[click:end]  # no batch started while the click was in flight
    assert answered[end + 1] == ("batch", "start")  # the deck picks up again the moment the click is done


def test_the_deck_is_not_left_waiting_by_a_click_that_fails(app, sessions, build_with, monkeypatch):
    """A click whose request fails releases the provider, so the deck still makes progress."""

    async def scenario():
        deck_id = (await app.state.decks.start(1))["deck_id"]
        job = app.state.decks.jobs[deck_id].task
        await asyncio.wait_for(build_with.batch_started.wait(), 5)

        def refuse(request):
            return json_reply({"items": []})  # no card for the asked id: an InvalidOutput

        monkeypatch.setattr(app.state.settings, "make_llm",
                            lambda purpose, **kw: mock_llm(refuse if kw.get("caller") == "word_card"
                                                           else build_with.deck_request))
        with pytest.raises(Exception):
            await app.state.cards.card_for(1, CUE, TERM)

        await asyncio.wait_for(job, 10)
        assert app.state.decks.cards(deck_id)["status"] == "done"

    asyncio.run(scenario())
