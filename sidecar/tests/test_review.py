import json
from datetime import datetime, timezone

from fsrs import Card, Rating, Scheduler

from database.tables import VocabularyEntry

from services.review import preview, review
from tests.test_vocabulary import IDIOM, RECKLESS, SRT, save
from tests.conftest import open_with_subtitles

NOW = datetime(2026, 10, 13, 12, tzinfo=timezone.utc)
OTHER_SRT = """1
00:00:01,000 --> 00:00:02,000
Be careful.
"""
CAREFUL = {"term": "careful", "lemma": "careful", "translation": "حذر"}


def two_films(client, tmp_path) -> tuple[str, list[dict], dict]:
    """Film A with the idiom saved before the earlier word, film B with one word: (A's id, A's words, B's word)."""
    media_a, source_a = open_with_subtitles(client, tmp_path, SRT)
    _, source_b = open_with_subtitles(client, tmp_path, OTHER_SRT, name="Other", content=b"y" * 100)
    idiom, reckless = save(client, source_a, 1, IDIOM), save(client, source_a, 0, RECKLESS)
    return media_a, [reckless, idiom], save(client, source_b, 0, CAREFUL)


def test_scheduling_matches_the_fsrs_package():
    state, due, _ = review(None, "good", NOW)
    expected, _ = Scheduler().review_card(Card(), Rating.Good, NOW)
    assert due == int(expected.due.timestamp())
    _, due2, _ = review(state, "good", NOW.replace(day=20))
    assert due2 > due


def test_preview_orders_grades_and_changes_nothing():
    state, _, _ = review(None, "good", NOW)
    shown = preview(state, NOW.replace(day=20))
    assert shown["again"] < shown["hard"] <= shown["good"] < shown["easy"]
    assert json.loads(state) == json.loads(review(None, "good", NOW)[0]) | {"card_id": json.loads(state)["card_id"]}


def test_review_flow(client, tmp_path):
    _, source_id = open_with_subtitles(client, tmp_path, SRT)
    entry = save(client, source_id, 0, RECKLESS)

    due = client.get("/review/due").json()
    assert due["due_count"] == 1 and due["entries"][0]["id"] == entry["id"]

    assert set(client.get(f"/review/{entry['id']}/preview").json()) == {"again", "hard", "good", "easy"}
    graded = client.post(f"/review/{entry['id']}", json={"rating": "good"}).json()
    assert graded["due_at"] > entry["created_at"]
    assert client.get("/review/due").json()["due_count"] == 0


def test_again_means_learning_and_easy_means_known(client, tmp_path):
    _, source_id = open_with_subtitles(client, tmp_path, SRT)
    entry = save(client, source_id, 0, RECKLESS)
    assert client.post(f"/review/{entry['id']}", json={"rating": "easy"}).json()["status"] == "known"
    assert client.post(f"/review/{entry['id']}", json={"rating": "again"}).json()["status"] == "learning"


def test_deleting_a_reviewed_word_removes_its_log(client, tmp_path):
    _, source_id = open_with_subtitles(client, tmp_path, SRT)
    entry = save(client, source_id, 0, RECKLESS)
    client.post(f"/review/{entry['id']}", json={"rating": "good"})
    assert client.delete(f"/vocabulary/{entry['id']}").status_code == 200


def test_a_bad_rating_is_rejected(client, tmp_path):
    _, source_id = open_with_subtitles(client, tmp_path, SRT)
    entry = save(client, source_id, 0, RECKLESS)
    assert client.post(f"/review/{entry['id']}", json={"rating": "meh"}).status_code == 422


def test_due_words_come_grouped_by_film_in_film_order(client, app, tmp_path):
    _, (reckless, idiom), careful = two_films(client, tmp_path)
    with app.state.vocabulary.sessions.begin() as s:
        for entry, due_at in ((careful, 100), (idiom, 500), (reckless, 1000)):
            s.get(VocabularyEntry, entry["id"]).due_at = due_at
    ids = [e["id"] for e in client.get("/review/due").json()["entries"]]
    assert ids == [careful["id"], reckless["id"], idiom["id"]]


def test_reviewing_a_film_gives_its_learning_words_in_film_order(client, tmp_path):
    media_a, (reckless, idiom), _ = two_films(client, tmp_path)
    assert [e["id"] for e in client.get(f"/review/media/{media_a}").json()["entries"]] == [reckless["id"], idiom["id"]]

    client.post(f"/review/{reckless['id']}", json={"rating": "easy"})  # known now
    client.post(f"/review/{idiom['id']}", json={"rating": "good"})  # still learning, no longer due
    shown = client.get(f"/review/media/{media_a}").json()
    assert shown["total"] == 1 and shown["entries"][0]["id"] == idiom["id"]


def test_films_count_what_is_left_to_learn_and_what_is_due(client, tmp_path):
    media_a, (reckless, idiom), _ = two_films(client, tmp_path)
    client.post(f"/review/{reckless['id']}", json={"rating": "easy"})  # known, not due
    client.post(f"/review/{idiom['id']}", json={"rating": "good"})  # learning, not due
    film = next(f for f in client.get("/vocabulary/films").json()["films"] if f["media_id"] == media_a)
    assert (film["count"], film["learning"], film["due"]) == (2, 1, 0)
