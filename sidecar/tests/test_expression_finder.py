import asyncio
import json


from conftest import LEARNER, json_reply, mock_llm
from services.vocabulary import ExpressionFinder, chunk_bounds, keep_real_expressions, with_overlap
CUES = [
    {"index": 0, "text": "The whole plan was insane."},
    {"index": 1, "text": "I can't believe you pulled\nit off."},
    {"index": 2, "text": "[cheering]\nDrinks are on me."},
    {"index": 3, "text": "Let's call it a day."},
    {"index": 4, "text": "Seriously, you PULLED IT OFF."},
]


def test_chunks_of_40_cover_every_cue_and_the_finder_sees_5_lines_before():
    assert chunk_bounds(100) == [(0, 40), (40, 80), (80, 100)]
    assert chunk_bounds(3) == [(0, 3)] and chunk_bounds(0) == []
    assert with_overlap(40, 80) == range(35, 80) and with_overlap(0, 40) == range(0, 40)


def test_prompt_numbers_lines_and_leaves_out_sound_descriptions():
    sent = []

    def handle(request):
        sent.append(json.loads(request.content)["messages"])
        return json_reply({"items": []})

    asyncio.run(ExpressionFinder(mock_llm(handle), LEARNER).ask_model(CUES[:3]))
    system, user = sent[0][:2]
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
    assert [c["lemma"] for c in keep_real_expressions(items, CUES)] == ["pulled it off"]


def test_matches_ignore_case_and_every_occurrence_is_found():
    [c] = keep_real_expressions([{"cue": 4, "text": "pulled it off", "type": "phrasal_verb"}], CUES)
    assert (c["term"], c["cue"], c["type"]) == ("pulled\nit off", 1, "phrasal_verb")  # the first occurrence is the context
    assert [(o["cue"], o["start"], o["text"]) for o in c["occurrences"]] == [(1, 20, "pulled\nit off"), (4, 15, "PULLED IT OFF")]


def test_duplicates_and_skipped_expressions_are_dropped():
    items = [
        {"cue": 3, "text": "call it a day", "type": "idiom"},
        {"cue": 3, "text": "Call it a day", "type": "idiom"},
        {"cue": 2, "text": "Drinks are on me", "type": "expression"},
    ]
    assert [c["lemma"] for c in keep_real_expressions(items, CUES, skip={"drinks are on me"})] == ["call it a day"]


def test_ask_model_returns_the_items():
    reply = {"items": [{"cue": 3, "text": "call it a day", "type": "idiom"}]}
    finder = ExpressionFinder(mock_llm(lambda r: json_reply(reply)), LEARNER)
    assert asyncio.run(finder.ask_model(CUES)) == reply["items"]
