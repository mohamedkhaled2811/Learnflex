from controllers.settings_controller import DEFAULT_SETTINGS
from services.vocabulary.word_picker import WordPicker, spread


def cues(*texts):
    return [{"index": i, "start_ms": i * 1000, "end_ms": i * 1000 + 900, "text": t} for i, t in enumerate(texts)]


def pick(*texts, level="C2", known=frozenset(), cap=150):
    picker = WordPicker("en", DEFAULT_SETTINGS["zipf_thresholds"], cap)
    return picker.pick(picker.tokenize(cues(*texts)), level, known)


def lemmas(*texts, **kw):
    return [w["lemma"] for w in pick(*texts, **kw)]


def test_stop_words_punctuation_and_numbers_are_dropped():
    assert lemmas("And then, after 300 years, the scoundrel...") == ["scoundrel"]


def test_interjections_are_dropped():
    assert lemmas("Ugh! Whoa, the scoundrel.") == ["scoundrel"]


def test_people_places_and_organizations_are_dropped():
    assert lemmas("Gandalf met the scoundrel in Mordor at Interpol.") == ["scoundrel"]


def test_level_threshold_keeps_only_rarer_words():
    text = "The cat was reluctant, a ruthless scoundrel."  # Zipf: cat 4.8, reluctant 3.8, ruthless 3.7, scoundrel 2.8
    assert lemmas(text, level="B1") == ["reluctant", "ruthless", "scoundrel"]
    assert lemmas(text, level="C1") == ["scoundrel"]


def test_words_wordfreq_never_saw_are_dropped():
    assert lemmas("The flibbertigoo scoundrel asdfqwer.") == ["scoundrel"]


def test_known_lemmas_are_dropped():
    assert lemmas("A ruthless scoundrel.", level="B1", known={"scoundrel"}) == ["ruthless"]


def test_occurrences_group_by_lemma_and_the_first_is_the_context():
    [c] = pick("Hello.", "Two scoundrels!", "One scoundrel left.")
    assert (c["lemma"], c["term"], c["cue"]) == ("scoundrel", "scoundrels", 1)
    assert c["occurrences"] == [
        {"cue": 1, "start": 4, "end": 14, "text": "scoundrels"},
        {"cue": 2, "start": 4, "end": 13, "text": "scoundrel"},
    ]


def test_sound_descriptions_songs_and_speakers_are_ignored_and_offsets_still_match():
    text = "[ominous rumbling]\nJOHN: That scoundrel!\n♪ glimmer of serendipity ♪"
    [c] = pick(text)
    o = c["occurrences"][0]
    assert c["lemma"] == "scoundrel" and text[o["start"]:o["end"]] == "scoundrel"


def test_cap_keeps_the_rarest_from_every_part_of_the_runtime():
    # 20 rare words packed into the first tenth, one common-ish word late in the film.
    candidates = [{"lemma": f"r{i}", "zipf": 1 + i / 100, "cue": i} for i in range(20)]
    candidates.append({"lemma": "late", "zipf": 4.4, "cue": 199})
    picked = spread(candidates, 3)
    assert [c["lemma"] for c in picked] == ["r0", "r1", "late"]


def test_results_are_in_time_order_with_or_without_the_cap():
    assert lemmas("A ruthless scoundrel.", "So reluctant.", level="B1") == ["ruthless", "scoundrel", "reluctant"]
    assert lemmas("A ruthless scoundrel.", "So reluctant.", level="B1", cap=2) == ["scoundrel", "reluctant"]
