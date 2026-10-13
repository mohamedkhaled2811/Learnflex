"""Picks the words in a film a learner probably doesn't know. No LLM: spaCy and word frequencies only.

A picked word is {"lemma", "term", "zipf", "cue", "occurrences"}. `term` and `cue` come from its first
occurrence. Each occurrence is {"cue", "start", "end", "text"}, with character offsets into the cue text.
"""

import itertools
from functools import lru_cache

import spacy
from wordfreq import zipf_frequency

from services.subtitles import blank_non_dialogue

DROP_POS = {"PROPN", "INTJ", "NUM", "PUNCT", "SYM", "SPACE", "X"}
DROP_ENTS = {"PERSON", "NORP", "FAC", "ORG", "GPE", "LOC"}  # people, groups, places, organizations
SLICES = 10  # the runtime is cut into this many parts when there are more words than the cap


@lru_cache
def _spacy_pipeline(lang: str):
    """The installed spaCy pipeline for a language; a blank one (no lemmas or entities) otherwise."""
    for name in (f"{lang}_core_web_sm", f"{lang}_core_news_sm"):
        try:
            return spacy.load(name, exclude=["parser"])
        except OSError:
            pass
    return spacy.blank(lang)


def lemmatize(lang: str, words: list[str]) -> set[str]:
    """The lemmas of single words, the same way the picker lemmatizes lines, so "went" matches "go"."""
    docs = _spacy_pipeline(lang).pipe(w.strip() for w in words if w.strip())
    return {(t.lemma_ or t.text).lower() for doc in docs for t in doc if t.is_alpha}


class WordPicker:
    """`zipf_thresholds`: per CEFR level, words rarer than this are worth a card. `cap`: most words per film."""

    def __init__(self, lang: str, zipf_thresholds: dict[str, float], cap: int):
        self.lang = lang
        self.zipf_thresholds = zipf_thresholds
        self.cap = cap

    def tokenize(self, cues: list[dict]) -> list[dict]:
        """Every token of every cue, except in sound descriptions, songs and speaker labels."""
        texts = (blank_non_dialogue(c["text"]) for c in cues)
        tokens = []
        for cue, doc in zip(cues, _spacy_pipeline(self.lang).pipe(texts)):
            for t in doc:
                if t.is_space:
                    continue
                tokens.append({
                    "text": t.text, "lemma": (t.lemma_ or t.text).lower(), "pos": t.pos_, "ent": t.ent_type_,
                    "stop": t.is_stop, "alpha": t.is_alpha, "num": t.like_num,
                    "cue": cue["index"], "start": t.idx, "end": t.idx + len(t.text),
                })
        return tokens

    def pick(self, tokens: list[dict], level: str, known: set[str] = frozenset()) -> list[dict]:
        """Rare, not-known words grouped by lemma, in time order, at most `cap`."""
        groups: dict[str, dict | None] = {}
        for t in tokens:
            if not _is_content(t) or t["lemma"] in known:
                continue
            if t["lemma"] not in groups:
                zipf = zipf_frequency(t["lemma"], self.lang)
                groups[t["lemma"]] = (
                    {"lemma": t["lemma"], "term": t["text"], "zipf": zipf, "cue": t["cue"], "occurrences": []}
                    if self._is_rare(zipf, level) else None
                )
            if (word := groups[t["lemma"]]) is not None:
                word["occurrences"].append({k: t[k] for k in ("cue", "start", "end", "text")})
        threshold = self.zipf_thresholds[level]
        words = sorted((w for w in groups.values() if w), key=lambda w: w["cue"])
        # Hardest first: rarer, and said more often in this film, so worth more to the learner.
        return spread(words, self.cap, key=lambda w: -len(w["occurrences"]) * (threshold - w["zipf"]))

    def count_content(self, tokens: list[dict], level: str) -> tuple[int, dict[str, int]]:
        """(number of content words, {rare lemma: occurrences}) for the comprehension estimate.
        Common words count as known; rare ones only once the learner says so."""
        content = [t for t in tokens if _is_content(t)]
        counts: dict[str, int] = {}
        for t in content:
            counts[t["lemma"]] = counts.get(t["lemma"], 0) + 1
        rare = {lemma: n for lemma, n in counts.items() if self._is_rare(zipf_frequency(lemma, self.lang), level)}
        return len(content), rare

    def _is_rare(self, zipf: float, level: str) -> bool:
        # Zipf 0 means wordfreq has never seen it: a typo, a name spaCy missed, or a made-up word.
        return 0 < zipf < self.zipf_thresholds[level]


def _is_content(t: dict) -> bool:
    """Could be worth learning: not a stop word, punctuation, number, interjection or name."""
    return t["alpha"] and not t["stop"] and not t["num"] and t["pos"] not in DROP_POS and t["ent"] not in DROP_ENTS


def spread(words: list[dict], cap: int, key=lambda w: w["zipf"]) -> list[dict]:
    """The best `cap` words by `key` (lowest first; default rarest), taken in turn from each tenth of the
    runtime so no part is left bare."""
    if len(words) <= cap:
        return words
    last = words[-1]["cue"] + 1
    slices = [[] for _ in range(SLICES)]
    for w in sorted(words, key=key):
        slices[w["cue"] * SLICES // last].append(w)
    picked = [w for turn in itertools.zip_longest(*slices) for w in turn if w][:cap]
    return sorted(picked, key=lambda w: w["cue"])
