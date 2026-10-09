import asyncio
import json

import httpx2 as httpx

from expressions import check, find, messages, windows
from llm import LLM

PROFILE = {"target_lang": "en", "native_lang": "ar", "level": "B1"}
CUES = [
    {"index": 0, "text": "The whole plan was insane."},
    {"index": 1, "text": "I can't believe you pulled\nit off."},
    {"index": 2, "text": "[cheering]\nDrinks are on me."},
    {"index": 3, "text": "Let's call it a day."},
    {"index": 4, "text": "Seriously, you PULLED IT OFF."},
]


def test_windows_of_40_overlap_by_5_and_cover_every_cue():
    cues = [{"index": i} for i in range(100)]
    ws = windows(cues)
    assert [(w[0]["index"], w[-1]["index"]) for w in ws] == [(0, 39), (35, 74), (70, 99)]
    assert windows(cues[:40]) == [cues[:40]]
    assert windows(cues[:3]) == [cues[:3]]


def test_prompt_numbers_lines_and_leaves_out_sound_descriptions():
    system, user = messages(CUES[:3], PROFILE)
    assert "Arabic-speaking learners of English at level B1" in system["content"]
    assert user["content"] == "[0] The whole plan was insane.\n[1] I can't believe you pulled it off.\n[2] Drinks are on me."


def test_invented_expressions_are_rejected():
    items = [
        {"cue": 1, "text": "pulled it off", "type": "phrasal_verb"},  # real, across the line break
        {"cue": 1, "text": "pull it off", "type": "phrasal_verb"},  # not in the line as written
        {"cue": 3, "text": "the whole nine yards", "type": "idiom"},  # not in the line at all
        {"cue": 0, "text": "call it a day", "type": "idiom"},  # in the film, but not in line 0
        {"cue": 99, "text": "insane", "type": "slang"},  # no such line
    ]
    assert [c["lemma"] for c in check(items, CUES)] == ["pulled it off"]


def test_matches_ignore_case_and_every_occurrence_is_found():
    [c] = check([{"cue": 4, "text": "pulled it off", "type": "phrasal_verb"}], CUES)
    assert (c["term"], c["cue"], c["type"]) == ("pulled\nit off", 1, "phrasal_verb")  # the first occurrence is the context
    assert [(o["cue"], o["start"], o["text"]) for o in c["occurrences"]] == [(1, 20, "pulled\nit off"), (4, 15, "PULLED IT OFF")]


def test_duplicates_from_overlapping_windows_and_known_expressions_are_dropped():
    items = [
        {"cue": 3, "text": "call it a day", "type": "idiom"},
        {"cue": 3, "text": "Call it a day", "type": "idiom"},
        {"cue": 2, "text": "Drinks are on me", "type": "expression"},
    ]
    assert [c["lemma"] for c in check(items, CUES, known={"drinks are on me"})] == ["call it a day"]


def test_find_sends_the_window_and_returns_the_items():
    reply = {"items": [{"cue": 3, "text": "call it a day", "type": "idiom"}]}
    transport = httpx.MockTransport(lambda r: httpx.Response(200, json={"choices": [{"message": {"content": json.dumps(reply)}}]}))
    llm = LLM("http://m/v1", "m", transport=transport)
    assert asyncio.run(find(llm, CUES, PROFILE)) == reply["items"]
