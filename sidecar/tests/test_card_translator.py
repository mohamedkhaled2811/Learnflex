import asyncio
import json

import httpx2 as httpx
import pytest

from conftest import LEARNER, json_reply, mock_llm, open_with_subtitles, use_llm
from services.llm import LLMError
from services.vocabulary import CardTranslator, card_request
from services.vocabulary.card_translator import BATCH_MAX

SRT = """1
00:00:01,000 --> 00:00:02,000
The whole plan was insane.

2
00:00:03,000 --> 00:00:04,000
I can't believe you pulled it off.

3
00:00:05,000 --> 00:00:06,000
Drinks are on me.
"""


def card(id_, **kw):
    return {
        "id": id_, "term": "pulled it off", "lemma": "pull off", "type": "phrasal_verb",
        "translation": "نجحت في ذلك", "meaning_in_context": "نجحت رغم الصعوبة",
        "explanation": "يقال عند إنجاز شيء صعب.", "register": "informal", "difficulty": "B2", "keep": True, **kw,
    }


@pytest.fixture
def setup(app, client, tmp_path, monkeypatch):
    _, source_id = open_with_subtitles(client, tmp_path, SRT)
    sent = []

    def use_model(*replies):
        def handle(request):
            sent.append(json.loads(request.content))
            return json_reply(replies[len(sent) - 1])

        use_llm(app, monkeypatch, handle)

    return client, source_id, sent, use_model


def test_card_for_a_clicked_word_uses_its_line_and_neighbours(setup):
    client, source_id, sent, use_model = setup
    use_model({"items": [card("c1", keep=False)]})
    r = client.post("/cards/single", json={"source_id": source_id, "cue_index": 1, "term": "pulled"})
    assert r.status_code == 200
    assert r.json()["translation"] == "نجحت في ذلك"  # keep:false is ignored on demand

    system, user = sent[0]["messages"][:2]
    assert "Arabic-speaking learner at level B1" in system["content"]
    assert json.loads(user["content"]) == [{
        "id": "c1", "term": "pulled", "line": "I can't believe you pulled it off.",
        "prev": "The whole plan was insane.", "next": "Drinks are on me.",
    }]


def test_a_card_for_another_id_is_an_error(setup):
    client, source_id, _, use_model = setup
    use_model({"items": [card("c9-1")]})
    r = client.post("/cards/single", json={"source_id": source_id, "cue_index": 1, "term": "pulled"})
    assert r.status_code == 502


def test_unknown_line_is_404(setup):
    client, source_id, _, use_model = setup
    use_model()
    assert client.post("/cards/single", json={"source_id": source_id, "cue_index": 99, "term": "x"}).status_code == 404


def test_no_model_chosen_is_409(client, tmp_path):
    _, source_id = open_with_subtitles(client, tmp_path, SRT)
    r = client.post("/cards/single", json={"source_id": source_id, "cue_index": 0, "term": "plan"})
    assert r.status_code == 409 and "Settings" in r.json()["detail"]


# Translating in batches (P2-3)


def items(n):
    return [{"id": f"c{i}-{i}", "term": f"word{i}", "line": "A line.", "prev": "", "next": ""} for i in range(n)]


def test_a_request_carries_the_line_and_its_neighbours():
    text = {0: "Before.", 1: "I pulled it off.", 2: "After."}
    assert card_request("7", "pulled it off", 1, text) == {
        "id": "7", "term": "pulled it off", "line": "I pulled it off.", "prev": "Before.", "next": "After."}
    assert card_request("8", "After", 2, text)["next"] == ""


def test_batches_hold_at_most_25_and_fit_the_context():
    batches = CardTranslator(mock_llm(None), LEARNER, 100_000).batches
    assert [len(b) for b in batches(items(60))] == [25, 25, 10]
    assert [len(b) for b in batches(items(60), first_size=5)] == [5, 25, 25, 5]
    small = CardTranslator(mock_llm(None), LEARNER, 4096).batches(items(60))
    assert all(len(b) < BATCH_MAX for b in small) and sum(map(len, small)) == 60
    assert [len(b) for b in CardTranslator(mock_llm(None), LEARNER, 10).batches(items(2))] == [1, 1]  # never empty


def run_batch(batch, *replies):
    """translate_batch against a fake server that answers with `replies` in turn (an int is an HTTP status)."""
    sent = []

    def handle(request):
        sent.append(json.loads(request.content))
        reply = replies[len(sent) - 1]
        if isinstance(reply, int):
            return httpx.Response(reply)
        return httpx.Response(200, json={"choices": [{"message": {"content": json.dumps(reply)}}]})

    translator = CardTranslator(mock_llm(handle, sleep=lambda s: asyncio.sleep(0)), LEARNER)
    return asyncio.run(translator.translate_batch(batch)), sent


def test_keep_false_is_dropped_and_missing_ids_are_retried_alone():
    batch = items(3)
    out, sent = run_batch(
        batch,
        {"items": [card("c0-0"), card("c1-1", keep=False), card("zzz")]},  # c2-2 missing, zzz unknown
        {"items": [card("c2-2")]},
    )
    assert out == {"c0-0": card("c0-0"), "c1-1": None, "c2-2": card("c2-2")}
    assert json.loads(sent[1]["messages"][1]["content"]) == [batch[2]]


def test_items_that_keep_failing_are_skipped_after_two_tries():
    bad = {"items": []}  # valid JSON, but no card for the id
    out, sent = run_batch(items(1), {"nope": 1}, {"nope": 1}, {"nope": 1}, bad, bad)
    assert out == {} and len(sent) == 5  # batch (1 + 2 fix-ups), then 2 single tries


def test_a_server_failure_on_a_single_item_stops_the_pass():
    with pytest.raises(LLMError):
        run_batch(items(1), 404, 404)


def test_a_batch_timeout_is_not_resent_one_card_at_a_time():
    """A transport failure on the whole batch must fail the pass, not fan out into one request per card.

    Retrying a stalled or unreachable server card by card multiplies the work (the seen 120 s ReadTimeout
    produced an immediate follow-up request); the job stops and resumes from the saved rows next time.
    """
    batch = items(3)
    sent = []

    def time_out(request):
        sent.append(json.loads(request.content))
        raise httpx.ReadTimeout("late response", request=request)

    translator = CardTranslator(mock_llm(time_out, sleep=lambda s: asyncio.sleep(0)), LEARNER)
    with pytest.raises(LLMError, match="ReadTimeout"):
        asyncio.run(translator.translate_batch(batch))

    assert len(sent) == 1  # one attempt at the whole batch, no per-card resends
    assert len(json.loads(sent[0]["messages"][1]["content"])) == 3


def test_a_batch_http_error_is_not_resent_one_card_at_a_time():
    """The same rule for a server that answers with errors: the pass fails instead of retrying per card."""
    batch = items(3)
    sent = []

    def handle(request):
        sent.append(json.loads(request.content))
        return httpx.Response(503, text="busy")

    translator = CardTranslator(mock_llm(handle, sleep=lambda s: asyncio.sleep(0)), LEARNER)
    with pytest.raises(LLMError):
        asyncio.run(translator.translate_batch(batch))

    assert all(len(json.loads(body["messages"][1]["content"])) == 3 for body in sent)
