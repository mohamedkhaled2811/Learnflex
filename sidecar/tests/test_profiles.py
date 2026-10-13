from sqlalchemy import delete

from controllers.deck_controller import cache_key
from database.tables import Profile
from repositories import WordStatusRepository
from tests.conftest import LEARNER

NEW = {"name": "Sara", "native_lang": "ar", "target_lang": "en", "level": "A2"}


def test_two_profiles_never_share_known_words(client, app):
    first = client.get("/profiles/active").json()
    client.post("/words/status", json={"lemma": "reckless", "status": "known"})
    second = client.post("/profiles", json=NEW).json()
    assert client.get("/profiles/active").json()["id"] == second["id"] != first["id"]

    with app.state.profiles.sessions.begin() as s:
        assert WordStatusRepository(s).known_lemmas(second["id"], "en") == set()
        assert WordStatusRepository(s).known_lemmas(first["id"], "en") == {"reckless"}


def test_list_and_activate(client):
    second = client.post("/profiles", json=NEW).json()
    listing = client.get("/profiles").json()
    assert [p["name"] for p in listing["profiles"]] == ["Me", "Sara"]
    assert listing["active_id"] == second["id"]
    assert client.post("/profiles/1/activate").json()["name"] == "Me"
    assert client.get("/profiles").json()["active_id"] == 1


def test_activating_an_unknown_profile_is_404(client):
    assert client.post("/profiles/99/activate").status_code == 404


def test_a_bad_level_is_rejected(client):
    assert client.post("/profiles", json={**NEW, "level": "D1"}).status_code == 422


def test_a_deleted_active_profile_falls_back_to_the_first(client, app):
    second = client.post("/profiles", json=NEW).json()
    with app.state.profiles.sessions.begin() as s:
        s.execute(delete(Profile).filter_by(id=second["id"]))
    assert client.get("/profiles/active").json()["id"] == 1


def test_each_profile_gets_its_own_deck():
    assert cache_key("m", "h", LEARNER, 1, "model") != cache_key("m", "h", LEARNER, 2, "model")


def test_top_n_marks_common_lemmas_known_and_keeps_learning_words(client, app):
    client.post("/words/status", json={"lemma": "go", "status": "learning"})
    added = client.post("/profiles/active/known-words", json={"top_n": 50}).json()["added"]
    with app.state.profiles.sessions.begin() as s:
        known = WordStatusRepository(s).known_lemmas(1, "en")
    assert added == len(known) > 0
    assert "be" in known and "the" in known
    assert "go" not in known  # was learning, stays learning


def test_imported_words_are_lemmatized(client, app):
    assert client.post("/profiles/active/known-words", json={"words": ["went", "Houses", " "]}).json() == {"added": 2}
    with app.state.profiles.sessions.begin() as s:
        assert WordStatusRepository(s).known_lemmas(1, "en") == {"go", "house"}


def test_creating_with_known_top_n_bootstraps_the_new_profile(client):
    client.post("/profiles", json={**NEW, "known_top_n": 20})
    assert client.post("/profiles/active/known-words", json={"top_n": 20}).json() == {"added": 0}
