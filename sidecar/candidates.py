"""Steps 1 and 2 of the pre-watch analysis: tokenize the cues, then pick the words worth a card.

No LLM here. A candidate is {"lemma", "term", "zipf", "cue", "occurrences"}; `term` and `cue`
come from the first occurrence (the card's context), and every occurrence gets a marker.
Occurrences are {"cue", "start", "end", "text"} with character offsets into the cue's `text`.
"""

import itertools
from functools import lru_cache

import spacy
from wordfreq import zipf_frequency

from settings import DEFAULTS
from subtitles import blank_non_dialogue

ZIPF_THRESHOLDS = DEFAULTS["zipf_thresholds"]
CAP = DEFAULTS["candidate_cap"]

DROP_POS = {"PROPN", "INTJ", "NUM", "PUNCT", "SYM", "SPACE", "X"}
DROP_ENTS = {"PERSON", "NORP", "FAC", "ORG", "GPE", "LOC"}  # people, groups, places, organizations
SLICES = 10  # the runtime is cut into this many parts when the cap applies


@lru_cache
def nlp_for(lang: str):
    """The installed spaCy pipeline for a language; a blank one (no lemmas or entities) otherwise."""
    for name in (f"{lang}_core_web_sm", f"{lang}_core_news_sm"):
        try:
            return spacy.load(name, exclude=["parser"])
        except OSError:
            pass
    return spacy.blank(lang)


def tokenize(cues: list[dict], lang: str) -> list[dict]:
    """Every token of every cue, with sound descriptions, songs and speaker labels left out."""
    texts = (blank_non_dialogue(c["text"]) for c in cues)
    tokens = []
    for cue, doc in zip(cues, nlp_for(lang).pipe(texts)):
        for t in doc:
            if t.is_space:
                continue
            tokens.append({
                "text": t.text, "lemma": (t.lemma_ or t.text).lower(), "pos": t.pos_, "ent": t.ent_type_,
                "stop": t.is_stop, "alpha": t.is_alpha, "num": t.like_num,
                "cue": cue["index"], "start": t.idx, "end": t.idx + len(t.text),
            })
    return tokens


def is_content(t: dict) -> bool:
    """A word that could be worth learning: not a stop word, punctuation, number, interjection or name."""
    return t["alpha"] and not t["stop"] and not t["num"] and t["pos"] not in DROP_POS and t["ent"] not in DROP_ENTS


def select(tokens: list[dict], lang: str, level: str, known: set[str] = frozenset(),
           thresholds: dict = ZIPF_THRESHOLDS, cap: int = CAP) -> list[dict]:
    """Candidates in time order: rare for the level, not known, grouped by lemma, at most `cap`."""
    groups: dict[str, dict] = {}
    for t in tokens:
        if not is_content(t) or t["lemma"] in known:
            continue
        if t["lemma"] not in groups:
            zipf = zipf_frequency(t["lemma"], lang)
            # Zipf 0 means wordfreq has never seen it: a typo, a name spaCy missed, or a made-up word.
            keep = 0 < zipf < thresholds[level]
            groups[t["lemma"]] = {"lemma": t["lemma"], "term": t["text"], "zipf": zipf, "cue": t["cue"], "occurrences": []} if keep else None
        c = groups[t["lemma"]]
        if c is not None:
            c["occurrences"].append({k: t[k] for k in ("cue", "start", "end", "text")})
    return spread(sorted((c for c in groups.values() if c), key=lambda c: c["cue"]), cap)


def content_counts(tokens: list[dict], lang: str, level: str, thresholds: dict = ZIPF_THRESHOLDS) -> dict:
    """For the comprehension estimate: how many content words the file has, and how often each rare lemma
    (below the level's threshold) occurs. Common words count as known; known rare lemmas are taken out later."""
    content = [t for t in tokens if is_content(t)]
    rare: dict[str, int] = {}
    for t in content:
        rare[t["lemma"]] = rare.get(t["lemma"], 0) + 1
    return {"total": len(content),
            "rare": {l: n for l, n in rare.items() if 0 < zipf_frequency(l, lang) < thresholds[level]}}


def spread(candidates: list[dict], cap: int) -> list[dict]:
    """The rarest `cap` candidates, taken in turn from each tenth of the runtime so no part is left bare."""
    if len(candidates) <= cap:
        return candidates
    last = candidates[-1]["cue"] + 1
    slices = [[] for _ in range(SLICES)]
    for c in sorted(candidates, key=lambda c: c["zipf"]):
        slices[c["cue"] * SLICES // last].append(c)
    picked = [c for turn in itertools.zip_longest(*slices) for c in turn if c][:cap]
    return sorted(picked, key=lambda c: c["cue"])
