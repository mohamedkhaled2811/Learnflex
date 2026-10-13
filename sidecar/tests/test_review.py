import json
from datetime import datetime, timezone

from fsrs import Card, Rating, Scheduler

from services.review import preview, review
from tests.test_vocabulary import RECKLESS, SRT, save
from tests.conftest import open_with_subtitles

NOW = datetime(2026, 10, 13, 12, tzinfo=timezone.utc)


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
