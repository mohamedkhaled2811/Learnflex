import asyncio
import json

import httpx2 as httpx
import pytest

from conftest import LEARNER, json_reply, mock_llm, use_llm
from controllers.settings_controller import DEFAULT_SETTINGS
from jobs import DeckBuilder
from repositories import DeckRepository, MediaRepository, SubtitleRepository

TEXTS = {2: "What a scoundrel.", 30: "Let us call it a day.", 50: "He was reluctant.",
         60: "A ruthless scoundrel again.", 77: "Such perfidious serendipity."}
LINE_MS = 2000  # cue i starts at i * 2 s; 80 cues make two chunks: 0–39 and 40–79


class Crash(Exception):
    pass


def fake_model(crash_on: int | None = None, never_translate: str | None = None):
    """Finds "call it a day" (plus one invented idiom) and writes a card for every request, with keep:false
    for "reluctant". Raises Crash on call number `crash_on`; never returns a card for `never_translate`."""
    calls = []

    def handle(request):
        calls.append(request)
        if len(calls) == crash_on:
            raise Crash
        system, user = (m["content"] for m in json.loads(request.content)["messages"][:2])
        if "Find idioms" in system:
            lines = [line.split("] ", 1) for line in user.splitlines()]
            items = [{"cue": int(i[1:]), "text": t, "type": "idiom"}
                     for i, line in lines for t in ("call it a day", "kick the bucket") if "call it" in line]
        else:
            items = [{"id": r["id"], "term": r["term"], "lemma": r["term"], "type": "word", "translation": "t",
                      "meaning_in_context": "m", "explanation": "e", "register": "neutral", "difficulty": "B2",
                      "keep": r["term"] != "reluctant"} for r in json.loads(user) if r["term"] != never_translate]
        return json_reply({"items": items})

    return handle, calls


def card_requests(calls) -> list[list[str]]:
    """The terms of each card-translation call, in order."""
    out = []
    for c in calls:
        system, user = (m["content"] for m in json.loads(c.content)["messages"][:2])
        if "Find idioms" not in system:
            out.append([r["term"] for r in json.loads(user)])
    return out


@pytest.fixture
def sessions(app):
    sessions = app.state.decks.sessions
    with sessions.begin() as s:
        MediaRepository(s).save_opened("m", "/movie.mkv", "Movie")
        SubtitleRepository(s).add_source("m", "external", "en", "/m.srt", "h", [
            {"index": i, "start_ms": i * LINE_MS, "end_ms": i * LINE_MS + 1500,
             "text": TEXTS.get(i, "Nothing much here."), "raw_text": ""} for i in range(80)])
    return sessions


def new_deck(sessions) -> int:
    with sessions.begin() as s:
        return DeckRepository(s).create(1, 1, "key", "m", 1).id


def build(sessions, deck_id, handle, events=None):
    builder = DeckBuilder(sessions, deck_id, mock_llm(handle), LEARNER, DEFAULT_SETTINGS)
    asyncio.run(builder.run((events if events is not None else []).append))


def saved_cards(sessions, deck_id):
    with sessions.begin() as s:
        repo = DeckRepository(s)
        return [(c["term"], c["type"], [o["cue_idx"] for o in c["occurrences"]])
                for c in repo.translated_cards(repo.get(deck_id), "en")]


EXPECTED = [
    ("scoundrel", "word", [2, 60]),
    ("call it a day", "idiom", [30]),
    ("ruthless", "word", [60]),
    ("perfidious", "word", [77]),
    ("serendipity", "word", [77]),
]


def test_a_full_run_translates_every_card_and_publishes_them(sessions):
    deck_id = new_deck(sessions)
    handle, calls = fake_model()
    events = []
    build(sessions, deck_id, handle, events)
    assert saved_cards(sessions, deck_id) == EXPECTED  # "reluctant" keep:false, "kick the bucket" invented
    # Chunk 0: its word, its expressions, the expression's card. Chunk 1: its words, its expressions.
    assert len(calls) == 5
    published = [c["term"] for e in events if e["type"] == "cards" for c in e["cards"]]
    assert published == ["scoundrel", "call it a day", "ruthless", "perfidious", "serendipity"]
    assert events[-1] == {"type": "progress", "step": "cards", "progress": 1, "cards": 5}
    with sessions.begin() as s:
        repo = DeckRepository(s)
        assert repo.get(deck_id).status == "done"
        first = repo.translated_cards(repo.get(deck_id), "en")[0]
        assert first["occurrences"][1] == {"cue_idx": 60, "start_ms": 120_000}  # time from the cue


def test_translation_starts_at_the_playhead(sessions):
    with sessions.begin() as s:
        MediaRepository(s).get("m").last_position_ms = 50 * LINE_MS  # watching line 50, in chunk 1
    deck_id = new_deck(sessions)
    handle, calls = fake_model()
    build(sessions, deck_id, handle)
    assert card_requests(calls) == [
        ["reluctant", "ruthless", "perfidious", "serendipity"],  # chunk 1 first
        ["scoundrel"], ["call it a day"],  # then the chunk before it
    ]


def test_the_subtitle_offset_is_taken_off_the_playhead(sessions):
    with sessions.begin() as s:
        media = MediaRepository(s).get("m")
        media.last_position_ms, media.subtitle_offset_ms = 50 * LINE_MS, 30 * LINE_MS  # cue time: line 20
    deck_id = new_deck(sessions)
    handle, calls = fake_model()
    build(sessions, deck_id, handle)
    assert card_requests(calls)[0] == ["scoundrel"]


def test_after_a_crash_only_untranslated_cards_are_sent_again(sessions):
    deck_id = new_deck(sessions)
    handle, _ = fake_model(crash_on=2)  # dies finding chunk 0's expressions, after "scoundrel" is saved
    with pytest.raises(Crash):
        build(sessions, deck_id, handle)
    assert [t for t, _, _ in saved_cards(sessions, deck_id)] == ["scoundrel"]

    handle, calls = fake_model()
    build(sessions, deck_id, handle)
    assert "scoundrel" not in sum(card_requests(calls), [])
    assert saved_cards(sessions, deck_id) == EXPECTED


def test_the_first_batch_is_small_so_the_quiz_starts_quickly(app):
    sessions = app.state.decks.sessions
    rare = "perfidious scoundrel obsequious sycophant ruthless serendipity reluctant lugubrious"
    with sessions.begin() as s:
        MediaRepository(s).save_opened("m", "/movie.mkv", "Movie")
        SubtitleRepository(s).add_source("m", "external", "en", "/m.srt", "h", [
            {"index": 0, "start_ms": 0, "end_ms": 1000, "text": rare, "raw_text": ""}])
    deck_id = new_deck(sessions)
    handle, calls = fake_model()
    build(sessions, deck_id, handle)
    assert [len(terms) for terms in card_requests(calls)] == [5, 3]


def test_failed_cards_are_asked_for_again_on_the_next_start(sessions):
    deck_id = new_deck(sessions)
    handle, _ = fake_model(never_translate="ruthless")
    build(sessions, deck_id, handle)
    assert "ruthless" not in [t for t, _, _ in saved_cards(sessions, deck_id)]

    handle, calls = fake_model()
    build(sessions, deck_id, handle)
    assert card_requests(calls) == [["ruthless"]]
    assert saved_cards(sessions, deck_id) == EXPECTED


def test_api_reuses_the_deck_until_an_input_changes(app, client, sessions, monkeypatch):
    use_llm(app, monkeypatch, fake_model()[0])
    first = client.post("/decks/start", json={"source_id": 1}).json()["deck_id"]
    assert client.post("/decks/start", json={"source_id": 1}).json()["deck_id"] == first
    client.put("/profiles/active", json={"level": "C1"})
    assert client.post("/decks/start", json={"source_id": 1}).json()["deck_id"] != first


def test_a_finished_deck_with_failed_cards_starts_again(app, client, sessions, monkeypatch):
    use_llm(app, monkeypatch, fake_model(never_translate="ruthless")[0])
    with client:
        deck_id = client.post("/decks/start", json={"source_id": 1}).json()["deck_id"]
        with client.stream("GET", f"/decks/{deck_id}/events") as s:
            list(s.iter_lines())
        assert client.get(f"/decks/{deck_id}/cards").json()["status"] == "done"
        assert client.post("/decks/start", json={"source_id": 1}).json()["status"] == "running"


def test_api_runs_the_builder_and_streams_its_events(app, client, sessions, monkeypatch):
    use_llm(app, monkeypatch, fake_model()[0])
    with client:  # keeps one event loop for the background job
        deck_id = client.post("/decks/start", json={"source_id": 1}).json()["deck_id"]
        with client.stream("GET", f"/decks/{deck_id}/events") as s:
            events = [json.loads(line[6:]) for line in s.iter_lines() if line.startswith("data: ")]
        assert events[-1] == {"type": "status", "status": "done"}
        body = client.get(f"/decks/{deck_id}/cards").json()
        assert body["status"] == "done" and body["progress"] == 1 and len(body["cards"]) == 5
        assert client.post("/decks/start", json={"source_id": 1}).json() == {"deck_id": deck_id, "status": "done"}
    assert client.get("/decks/999/cards").status_code == 404


def test_quiz_answers_set_word_status_and_the_comprehension_counts(app, client, sessions, monkeypatch):
    use_llm(app, monkeypatch, fake_model()[0])
    with client:
        deck_id = client.post("/decks/start", json={"source_id": 1}).json()["deck_id"]
        with client.stream("GET", f"/decks/{deck_id}/events") as s:
            list(s.iter_lines())
        before = client.get(f"/decks/{deck_id}/cards").json()
        assert {c["lemma"]: c["status"] for c in before["cards"]}["scoundrel"] is None
        # Content words: "scoundrel" ×2, "call", "day", "reluctant", "ruthless", "perfidious", "serendipity".
        assert before["comprehension"] == {"total": 8, "unknown": {
            "scoundrel": 2, "reluctant": 1, "ruthless": 1, "perfidious": 1, "serendipity": 1}}

        assert client.post("/words/status", json={"lemma": "scoundrel", "status": "known"}).status_code == 200
        assert client.post("/words/status", json={"lemma": "ruthless", "status": "unknown"}).status_code == 200
        assert client.post("/words/status", json={"lemma": "x", "status": "maybe"}).status_code == 422
        after = client.get(f"/decks/{deck_id}/cards").json()
        assert {c["lemma"]: c["status"] for c in after["cards"]} == {
            "scoundrel": "known", "call it a day": None, "ruthless": "unknown", "perfidious": None,
            "serendipity": None}
        assert "scoundrel" not in after["comprehension"]["unknown"]
