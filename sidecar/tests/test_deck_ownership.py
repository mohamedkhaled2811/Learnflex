"""Who may build a deck: one sidecar process at a time, recorded in the database.

A Flutter hot restart can leave the previous sidecar running against the same data folder. Both would
resume the same deck and send the same batches; the `deck_workers` claim is what keeps them apart.
"""

import asyncio
import json

import pytest

from conftest import json_reply, mock_llm
from controllers.deck_controller import DeckController
from repositories import DeckRepository, MediaRepository, SubtitleRepository

LINE_MS = 2000


@pytest.fixture
def sessions(app):
    sessions = app.state.decks.sessions
    with sessions.begin() as s:
        MediaRepository(s).save_opened("m", "/movie.mkv", "Movie")
        SubtitleRepository(s).add_source("m", "external", "en", "/m.srt", "h", [
            {"index": i, "start_ms": i * LINE_MS, "end_ms": i * LINE_MS + 1500,
             "text": "A perfidious scoundrel.", "raw_text": ""} for i in range(4)])
    return sessions


def a_deck(sessions) -> int:
    """A stored deck row, so the claim helpers have something to point at."""
    with sessions.begin() as s:
        return DeckRepository(s).create(1, 1, "key", "m", 1).id


def test_a_deck_claim_belongs_to_one_instance_at_a_time(sessions):
    deck_id = a_deck(sessions)
    with sessions.begin() as s:
        assert DeckRepository(s).claim_deck(deck_id, "a", 1) is True
    with sessions.begin() as s:
        repo = DeckRepository(s)
        assert repo.claim_deck(deck_id, "b", 2) is False
        assert repo.deck_owner(deck_id) == "a"
    with sessions.begin() as s:
        DeckRepository(s).release_deck(deck_id, "a")
    with sessions.begin() as s:
        repo = DeckRepository(s)
        assert repo.deck_owner(deck_id) is None
        assert repo.claim_deck(deck_id, "b", 2) is True


def test_a_stale_heartbeat_is_taken_over(sessions):
    """A process that died mid-build must not lock the deck forever."""
    deck_id = a_deck(sessions)
    with sessions.begin() as s:
        DeckRepository(s).claim_deck(deck_id, "dead", 1, now_ms=0)
    with sessions.begin() as s:
        repo = DeckRepository(s)
        assert repo.claim_deck(deck_id, "b", 2) is True
        assert repo.deck_owner(deck_id) == "b"


def test_a_heartbeat_only_refreshes_the_owner(sessions):
    deck_id = a_deck(sessions)
    with sessions.begin() as s:
        repo = DeckRepository(s)
        repo.claim_deck(deck_id, "a", 1, now_ms=1000)
        assert repo.heartbeat_deck(deck_id, "a", now_ms=2000) is True
        assert repo.heartbeat_deck(deck_id, "b", now_ms=2000) is False


def test_a_second_instance_does_not_start_a_builder_for_a_claimed_deck(app, monkeypatch, sessions):
    """The regression the trace showed as two five-item batches 14 s apart."""
    started = asyncio.Event()
    release = asyncio.Event()
    built_by = []

    class StubBuilder:
        def __init__(self, sessions_, deck_id, llm, learner, settings, instance_id="", turns=None):
            built_by.append(instance_id)

        async def run(self, publish):
            started.set()
            await release.wait()

    monkeypatch.setattr("controllers.deck_controller.DeckBuilder", StubBuilder)
    monkeypatch.setattr(app.state.settings, "make_llm",
                        lambda purpose, **kw: mock_llm(lambda r: json_reply({"items": []})))
    deck_id = []

    async def scenario():
        a = DeckController(sessions, app.state.settings, app.state.profiles, instance_id="a")
        b = DeckController(sessions, app.state.settings, app.state.profiles, instance_id="b")
        first = await a.start(1)
        deck_id.append(first["deck_id"])
        await asyncio.wait_for(started.wait(), 1)

        second = await b.start(1)
        assert second == {"deck_id": first["deck_id"], "status": "running"}
        assert b.jobs == {}  # no second builder for the same deck

        release.set()
        await asyncio.sleep(0.05)  # let a's builder end and hand the claim back

    asyncio.run(scenario())
    assert built_by == ["a"]
    with sessions.begin() as s:
        assert DeckRepository(s).deck_owner(deck_id[0]) is None  # released, so a later run can resume


def test_another_instance_claimed_deck_holds_its_claim_while_it_works(sessions):
    """Whoever refuses the duplicate must not leave the owner's claim touched."""
    deck_id = a_deck(sessions)
    with sessions.begin() as s:
        DeckRepository(s).claim_deck(deck_id, "a", 1, now_ms=1000)
    with sessions.begin() as s:
        assert DeckRepository(s).claim_deck(deck_id, "b", 2, now_ms=1000) is False
        assert DeckRepository(s).deck_owner(deck_id) == "a"


def test_events_follow_the_database_when_another_instance_owns_the_deck(app, client, sessions):
    """With no local job, the stream reports the stored state instead of leaving the app waiting."""
    deck_id = a_deck(sessions)
    with sessions.begin() as s:
        repo = DeckRepository(s)
        repo.claim_deck(deck_id, "other", 1)
        repo.set_status(deck_id, "done")

    body = "".join(client.get(f"/decks/{deck_id}/events").iter_text())
    events = [json.loads(line[6:]) for line in body.splitlines() if line.startswith("data: ")]
    assert events[-1] == {"type": "status", "status": "done"}
