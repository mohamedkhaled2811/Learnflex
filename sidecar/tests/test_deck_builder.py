import asyncio
import json

import httpx2 as httpx
import pytest

from conftest import LEARNER, json_reply, mock_llm, use_llm
from controllers.settings_controller import DEFAULT_SETTINGS
from jobs import BackgroundJob, DeckBuilder
from repositories import DeckRepository, MediaRepository, SubtitleRepository, VocabularyRepository, WordStatusRepository

TEXTS = {2: "What a scoundrel.", 30: "Let us call it a day.", 50: "He was reluctant.",
         60: "A ruthless scoundrel again.", 77: "Such perfidious serendipity."}
LINE_MS = 2000  # cue i starts at i * 2 s; 80 cues make two chunks: 0–39 and 40–79


class Crash(Exception):
    pass


def fake_model(crash_on: int | None = None, never_translate: str | None = None):
    """Finds "call it a day" (plus one invented idiom) and writes a card for every request. Raises Crash on
    call number `crash_on`; never returns a card for `never_translate`."""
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
                      "meaning_in_context": "m", "explanation": "e", "register": "neutral", "difficulty": "B2"}
                     for r in json.loads(user) if r["term"] != never_translate]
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


def run(sessions, deck_id, step, handle, events=None):
    builder = DeckBuilder(sessions, deck_id, mock_llm(handle), LEARNER, DEFAULT_SETTINGS)
    asyncio.run(getattr(builder, step)((events if events is not None else []).append))


def answer(sessions, status, *lemmas):
    with sessions.begin() as s:
        for lemma in lemmas:
            WordStatusRepository(s).save(1, "en", lemma, status)


def deck_cards(sessions, deck_id):
    with sessions.begin() as s:
        repo = DeckRepository(s)
        return repo.cards(repo.get(deck_id), "en")


def translated(sessions, deck_id):
    return [c["term"] for c in deck_cards(sessions, deck_id) if c["translated"]]


ALL = ["scoundrel", "call it a day", "reluctant", "ruthless", "perfidious", "serendipity"]


def test_prepare_sends_every_card_untranslated_and_waits_for_the_quiz(sessions):
    deck_id = new_deck(sessions)
    handle, calls = fake_model()
    events = []
    run(sessions, deck_id, "prepare", handle, events)
    assert card_requests(calls) == []  # nothing translated before the quiz
    assert len(calls) == 2  # one expression search per chunk
    cards = deck_cards(sessions, deck_id)
    assert [c["term"] for c in cards] == ALL  # "kick the bucket" is invented
    assert not any(c["translated"] for c in cards)
    assert cards[0]["occurrences"][1] == {"cue_idx": 60, "start_ms": 120_000}  # time from the cue
    published = [c["term"] for e in events if e["type"] == "cards" for c in e["cards"]]
    assert sorted(published) == sorted(ALL)
    assert events[-1] == {"type": "progress", "step": "expressions", "progress": 1}
    with sessions.begin() as s:
        assert DeckRepository(s).get(deck_id).status == "quiz"


def test_quiz_answers_given_so_far_hide_expressions_found_later(sessions):
    answer(sessions, "known", "call it a day")
    deck_id = new_deck(sessions)
    run(sessions, deck_id, "prepare", fake_model()[0])
    assert "call it a day" not in [c["term"] for c in deck_cards(sessions, deck_id)]


def test_cards_say_whether_their_word_is_already_saved(sessions):
    deck_id = new_deck(sessions)
    run(sessions, deck_id, "prepare", fake_model()[0])
    with sessions.begin() as s:
        VocabularyRepository(s).add(profile_id=1, lang="en", lemma="call it a day", term="call it a day",
                                    kind="idiom", translation="t", explanation="e", sentence="s")
    saved = {c["term"]: c["saved"] for c in deck_cards(sessions, deck_id)}
    assert saved["call it a day"] is True
    assert not any(v for term, v in saved.items() if term != "call it a day")


def test_translate_sends_only_the_cards_marked_unknown(sessions):
    deck_id = new_deck(sessions)
    run(sessions, deck_id, "prepare", fake_model()[0])
    answer(sessions, "unknown", "scoundrel", "call it a day", "serendipity")
    answer(sessions, "known", "ruthless")  # "reluctant" and "perfidious" never answered
    handle, calls = fake_model()
    events = []
    run(sessions, deck_id, "translate", handle, events)
    assert card_requests(calls) == [["scoundrel", "call it a day"], ["serendipity"]]
    assert translated(sessions, deck_id) == ["scoundrel", "call it a day", "serendipity"]
    published = [c["term"] for e in events if e["type"] == "cards" for c in e["cards"]]
    assert published == ["scoundrel", "call it a day", "serendipity"]
    with sessions.begin() as s:
        assert DeckRepository(s).get(deck_id).status == "done"


def test_with_nothing_marked_unknown_nothing_is_translated(sessions):
    deck_id = new_deck(sessions)
    run(sessions, deck_id, "prepare", fake_model()[0])
    handle, calls = fake_model()
    run(sessions, deck_id, "translate", handle)
    assert calls == [] and translated(sessions, deck_id) == []


def test_translation_starts_at_the_playhead(sessions):
    with sessions.begin() as s:
        MediaRepository(s).get("m").last_position_ms = 50 * LINE_MS  # watching line 50, in chunk 1
    deck_id = new_deck(sessions)
    run(sessions, deck_id, "prepare", fake_model()[0])
    answer(sessions, "unknown", *ALL)
    handle, calls = fake_model()
    run(sessions, deck_id, "translate", handle)
    assert card_requests(calls) == [
        ["reluctant", "ruthless", "perfidious", "serendipity"],  # chunk 1 first
        ["scoundrel", "call it a day"],  # then the chunk before it
    ]


def test_the_subtitle_offset_is_taken_off_the_playhead(sessions):
    with sessions.begin() as s:
        media = MediaRepository(s).get("m")
        media.last_position_ms, media.subtitle_offset_ms = 50 * LINE_MS, 30 * LINE_MS  # cue time: line 20
    deck_id = new_deck(sessions)
    run(sessions, deck_id, "prepare", fake_model()[0])
    answer(sessions, "unknown", *ALL)
    handle, calls = fake_model()
    run(sessions, deck_id, "translate", handle)
    assert card_requests(calls)[0] == ["scoundrel", "call it a day"]


def test_after_a_crash_only_untranslated_cards_are_sent_again(sessions):
    deck_id = new_deck(sessions)
    handle, _ = fake_model(crash_on=2)  # dies finding chunk 1's expressions, after chunk 0's are saved
    with pytest.raises(Crash):
        run(sessions, deck_id, "prepare", handle)
    handle, calls = fake_model()
    run(sessions, deck_id, "prepare", handle)
    assert len(calls) == 1  # only chunk 1 is searched again

    answer(sessions, "unknown", *ALL)
    handle, _ = fake_model(crash_on=2)  # dies on chunk 1's cards, after chunk 0's are saved
    with pytest.raises(Crash):
        run(sessions, deck_id, "translate", handle)
    assert translated(sessions, deck_id) == ["scoundrel", "call it a day"]
    handle, calls = fake_model()
    run(sessions, deck_id, "translate", handle)
    assert card_requests(calls) == [["reluctant", "ruthless", "perfidious", "serendipity"]]


def test_the_first_batch_is_small_so_the_feed_starts_quickly(app):
    sessions = app.state.decks.sessions
    rare = "perfidious scoundrel obsequious sycophant ruthless serendipity reluctant lugubrious"
    with sessions.begin() as s:
        MediaRepository(s).save_opened("m", "/movie.mkv", "Movie")
        SubtitleRepository(s).add_source("m", "external", "en", "/m.srt", "h", [
            {"index": 0, "start_ms": 0, "end_ms": 1000, "text": rare, "raw_text": ""}])
    deck_id = new_deck(sessions)
    run(sessions, deck_id, "prepare", fake_model()[0])
    answer(sessions, "unknown", *rare.split())
    handle, calls = fake_model()
    run(sessions, deck_id, "translate", handle)
    assert [len(terms) for terms in card_requests(calls)] == [5, 3]


def test_failed_cards_are_asked_for_again_on_the_next_translate(sessions):
    deck_id = new_deck(sessions)
    run(sessions, deck_id, "prepare", fake_model()[0])
    answer(sessions, "unknown", *ALL)
    run(sessions, deck_id, "translate", fake_model(never_translate="ruthless")[0])
    assert "ruthless" not in translated(sessions, deck_id)

    handle, calls = fake_model()
    run(sessions, deck_id, "translate", handle)
    assert card_requests(calls) == [["ruthless"]]
    assert translated(sessions, deck_id) == ALL


def events_of(client, deck_id):
    with client.stream("GET", f"/decks/{deck_id}/events") as s:
        return [json.loads(line[6:]) for line in s.iter_lines() if line.startswith("data: ")]


def test_api_reuses_the_deck_until_an_input_changes(app, client, sessions, monkeypatch):
    use_llm(app, monkeypatch, fake_model()[0])
    first = client.post("/decks/start", json={"source_id": 1}).json()["deck_id"]
    assert client.post("/decks/start", json={"source_id": 1}).json()["deck_id"] == first
    client.put("/profiles/active", json={"level": "C1"})
    assert client.post("/decks/start", json={"source_id": 1}).json()["deck_id"] != first


def test_api_prepares_the_quiz_then_translates_after_it(app, client, sessions, monkeypatch):
    use_llm(app, monkeypatch, fake_model()[0])
    with client:  # keeps one event loop for the background job
        deck_id = client.post("/decks/start", json={"source_id": 1}).json()["deck_id"]
        assert events_of(client, deck_id)[-1] == {"type": "status", "status": "done"}
        body = client.get(f"/decks/{deck_id}/cards").json()
        assert body["status"] == "quiz" and body["progress"] == 1 and len(body["cards"]) == 6
        assert client.post("/decks/start", json={"source_id": 1}).json() == {"deck_id": deck_id, "status": "quiz"}

        client.post("/words/status", json={"lemma": "ruthless", "status": "unknown"})
        r = client.post(f"/decks/{deck_id}/translate").json()
        assert r == {"deck_id": deck_id, "status": "translating"}
        events_of(client, deck_id)
        body = client.get(f"/decks/{deck_id}/cards").json()
        assert body["status"] == "done"
        assert [c["term"] for c in body["cards"] if c["translated"]] == ["ruthless"]
        assert client.post("/decks/start", json={"source_id": 1}).json() == {"deck_id": deck_id, "status": "done"}
    assert client.get("/decks/999/cards").status_code == 404
    assert client.post("/decks/999/translate").status_code == 404


def test_translate_stops_preparing_first(app, client, sessions, monkeypatch):
    def no_calls(request):
        raise AssertionError("no model call expected")
    use_llm(app, monkeypatch, no_calls)
    with client:
        with sessions.begin() as s:
            deck_id = DeckRepository(s).create(1, 1, "key", "m", 1).id
        controller = app.state.decks

        async def scenario():
            blocker = asyncio.Event()
            job = BackgroundJob("prepare")
            job.start(lambda publish: blocker.wait())
            controller.jobs[deck_id] = job
            r = await controller.translate(deck_id)
            assert job.task.cancelled() or job.task.done()
            await controller.jobs[deck_id].task
            return r

        assert client.portal.call(scenario) == {"deck_id": deck_id, "status": "translating"}
        assert client.get(f"/decks/{deck_id}/cards").json()["status"] == "done"


def test_quiz_answers_set_word_status_and_the_comprehension_counts(app, client, sessions, monkeypatch):
    use_llm(app, monkeypatch, fake_model()[0])
    with client:
        deck_id = client.post("/decks/start", json={"source_id": 1}).json()["deck_id"]
        events_of(client, deck_id)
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
            "scoundrel": "known", "call it a day": None, "reluctant": None, "ruthless": "unknown",
            "perfidious": None, "serendipity": None}
        assert "scoundrel" not in after["comprehension"]["unknown"]
