import csv
import io
import os

from sqlalchemy import delete

from database.tables import Card, CardOccurrence, Deck, DeckChunk, DeckRareLemma
from services.export import obsidian_notes, to_csv
from tests.conftest import open_with_subtitles

SRT = """1
00:00:01,000 --> 00:00:03,000
That was reckless, and you know it.

2
00:00:04,000 --> 00:00:06,000
Let's call it a day.
"""
RECKLESS = {"term": "reckless", "lemma": "reckless", "type": "word", "translation": "متهوّر",
            "explanation": "Doing something dangerous without thinking.", "ipa": "/ˈrek.ləs/"}
IDIOM = {"term": "call it a day", "kind": "idiom", "translation": "ننهي العمل", "explanation": "Stop for now."}


def save(client, source_id, cue_index, card):
    r = client.post("/vocabulary", json={"source_id": source_id, "cue_index": cue_index, "card": card})
    assert r.status_code == 200, r.text
    return r.json()


def test_saving_copies_the_card_and_its_line(client, tmp_path):
    media_id, source_id = open_with_subtitles(client, tmp_path, SRT)
    entry = save(client, source_id, 0, RECKLESS)
    assert entry["sentence"] == "That was reckless, and you know it."
    assert (entry["start_ms"], entry["end_ms"], entry["media_id"]) == (1000, 3000, media_id)
    assert (entry["kind"], entry["status"], entry["media_title"], entry["file_exists"]) == ("word", "learning", "Movie", True)


def test_saved_words_survive_deleting_the_deck_cache(client, app, tmp_path):
    _, source_id = open_with_subtitles(client, tmp_path, SRT)
    save(client, source_id, 0, RECKLESS)
    with app.state.vocabulary.sessions.begin() as s:
        for table in (CardOccurrence, Card, DeckChunk, DeckRareLemma, Deck):
            s.execute(delete(table))
    [entry] = client.get("/vocabulary").json()["entries"]
    assert entry["translation"] == "متهوّر"


def test_saving_twice_updates_one_entry(client, tmp_path):
    _, source_id = open_with_subtitles(client, tmp_path, SRT)
    first = save(client, source_id, 0, RECKLESS)
    again = save(client, source_id, 0, {**RECKLESS, "translation": "طائش"})
    assert again["id"] == first["id"]
    assert client.get("/vocabulary").json()["total"] == 1


def test_saving_an_unknown_line_is_404(client, tmp_path):
    _, source_id = open_with_subtitles(client, tmp_path, SRT)
    r = client.post("/vocabulary", json={"source_id": source_id, "cue_index": 9, "card": RECKLESS})
    assert r.status_code == 404


def test_filters_search_and_notes(client, tmp_path):
    _, source_id = open_with_subtitles(client, tmp_path, SRT)
    reckless = save(client, source_id, 0, RECKLESS)
    save(client, source_id, 1, IDIOM)
    client.post("/words/status", json={"lemma": "reckless", "status": "known"})
    client.patch(f"/vocabulary/{reckless['id']}", json={"notes": "my boss says this"})

    terms = lambda **params: [e["term"] for e in client.get("/vocabulary", params=params).json()["entries"]]  # noqa: E731
    assert terms(status="known") == ["reckless"]
    assert terms(status="learning") == ["call it a day"]
    assert terms(kind="idiom") == ["call it a day"]
    assert terms(q="BOSS") == ["reckless"]
    assert terms(q="%") == []  # matched literally, not as a wildcard
    assert terms(sort="az") == ["call it a day", "reckless"]


def test_delete_keeps_the_word_status(client, tmp_path):
    _, source_id = open_with_subtitles(client, tmp_path, SRT)
    entry = save(client, source_id, 0, RECKLESS)
    assert client.delete(f"/vocabulary/{entry['id']}").status_code == 200
    assert client.get("/vocabulary").json()["total"] == 0
    assert client.delete(f"/vocabulary/{entry['id']}").status_code == 404
    save(client, source_id, 0, RECKLESS)
    assert client.get("/vocabulary", params={"status": "learning"}).json()["total"] == 1


def test_another_profile_does_not_see_the_words(client, tmp_path):
    _, source_id = open_with_subtitles(client, tmp_path, SRT)
    entry = save(client, source_id, 0, RECKLESS)
    client.post("/profiles", json={"name": "Sara", "native_lang": "ar", "target_lang": "en", "level": "A2"})
    assert client.get("/vocabulary").json()["total"] == 0
    assert client.patch(f"/vocabulary/{entry['id']}", json={"notes": "x"}).status_code == 404


def test_a_moved_file_reports_it_cannot_play(client, tmp_path):
    _, source_id = open_with_subtitles(client, tmp_path, SRT)
    save(client, source_id, 0, RECKLESS)
    os.rename(tmp_path / "Movie.mkv", tmp_path / "Elsewhere.mkv")
    [entry] = client.get("/vocabulary").json()["entries"]
    assert entry["file_exists"] is False
    assert entry["sentence"]


def test_export_csv_of_one_film(client, tmp_path):
    media_id, source_id = open_with_subtitles(client, tmp_path, SRT)
    save(client, source_id, 0, RECKLESS)
    _, other = open_with_subtitles(client, tmp_path, SRT.replace("reckless", "careless"), name="Other",
                                   content=b"y" * 100)  # media ids come from the content
    save(client, other, 0, {**RECKLESS, "term": "careless", "lemma": "careless"})

    out = tmp_path / "words.csv"
    r = client.post("/vocabulary/export", json={"format": "csv", "path": str(out), "media_id": media_id})
    assert r.json()["written"] == 1
    [row] = csv.DictReader(io.StringIO(out.read_text(encoding="utf-8-sig")))
    assert (row["term"], row["film"], row["timestamp"]) == ("reckless", "Movie", "00:00:01")

    client.post("/vocabulary/export", json={"format": "csv", "path": str(out)})
    assert len(list(csv.DictReader(io.StringIO(out.read_text(encoding="utf-8-sig"))))) == 2


def test_export_obsidian_writes_a_note_per_word_and_an_index(client, tmp_path):
    _, source_id = open_with_subtitles(client, tmp_path, SRT)
    save(client, source_id, 0, RECKLESS)
    save(client, source_id, 1, IDIOM)
    vault = tmp_path / "vault" / "Learnflex"
    (tmp_path / "vault").mkdir()
    assert client.post("/vocabulary/export", json={"format": "obsidian", "path": str(vault)}).json()["written"] == 2
    assert sorted(p.name for p in vault.iterdir()) == ["Learnflex vocabulary.md", "call it a day.md", "reckless.md"]
    note = (vault / "reckless.md").read_text()
    assert 'translation: "متهوّر"' in note
    assert "> That was **reckless**, and you know it." in note
    assert "- [[reckless]] · متهوّر" in (vault / "Learnflex vocabulary.md").read_text()


def test_films_lists_each_film_with_its_word_count(client, tmp_path):
    media_id, source_id = open_with_subtitles(client, tmp_path, SRT)
    save(client, source_id, 0, RECKLESS)
    save(client, source_id, 1, IDIOM)
    assert client.get("/vocabulary/films").json() == {"films": [{"media_id": media_id, "title": "Movie", "count": 2, "learning": 2, "due": 2}]}


def test_export_to_a_missing_folder_is_rejected(client, tmp_path):
    r = client.post("/vocabulary/export", json={"format": "csv", "path": str(tmp_path / "no" / "words.csv")})
    assert r.status_code == 422
    assert client.post("/vocabulary/export", json={"format": "csv", "path": "words.csv"}).status_code == 422


ENTRY = {"term": "a/b", "translation": "x", "explanation": "", "sentence": "", "kind": "word", "status": "learning",
         "notes": None, "media_title": None, "start_ms": None, "created_at": 0}


def test_note_names_are_safe_and_unique_ignoring_case():
    notes = obsidian_notes([ENTRY, {**ENTRY, "term": "AB"}, {**ENTRY, "term": "ab"}], "Index")
    assert list(notes) == ["ab.md", "AB (2).md", "ab (3).md", "Index.md"]  # "a/b" loses its slash


def test_csv_quotes_commas_and_newlines():
    [row] = csv.DictReader(io.StringIO(to_csv([{**ENTRY, "notes": "one, two\nthree"}])))
    assert row["notes"] == "one, two\nthree"
