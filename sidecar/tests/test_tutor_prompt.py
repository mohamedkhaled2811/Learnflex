import pytest

from conftest import LEARNER
from services.tutor.tutor_prompt import (
    CONTEXT_MAX_CHARS,
    CONTEXT_MAX_CUES,
    clock,
    recent_transcript,
    supplied_transcript,
    tutor_messages,
)

# One line every 2 s for 10 minutes; each text names its own index so leaks are easy to spot.
CUES = [{"index": i, "start_ms": i * 2000, "end_ms": i * 2000 + 1500, "text": f"line {i} says something"} for i in range(300)]


def lines_in(text: str) -> set[int]:
    return {int(w.split()[2]) for w in text.splitlines() if w.startswith("[")} if text else set()


@pytest.mark.parametrize("position_ms", range(0, 600_000, 777))
def test_spoiler_rule_no_cue_after_the_position_on_the_legacy_path(position_ms):
    """Legacy path only (no supplied context): fails if any cue that starts after
    the current position gets into the prompt. Supplied context is a separate path:
    the app-chosen window may carry bounded following cues, and those are the
    caller's to bound — see test_supplied_context_replaces_the_legacy_window."""
    system = tutor_messages(LEARNER, "Film", CUES, position_ms, "What did he say?", context_cues=[])[0]["content"]
    for i in range(300):
        if CUES[i]["start_ms"] > position_ms:
            assert f"line {i} says" not in system


def test_absent_and_empty_context_both_fall_back_to_the_legacy_window():
    absent = tutor_messages(LEARNER, "Film", CUES, 10_000, "What did he say?")[0]["content"]
    empty = tutor_messages(LEARNER, "Film", CUES, 10_000, "What did he say?", context_cues=[])[0]["content"]
    assert absent == empty


def test_supplied_context_replaces_the_legacy_window():
    """Supplied cues reach the prompt verbatim, in supplied order — including a
    following cue after the position and its speaker — and no cue outside the
    supplied context does, even one the legacy window would have included."""
    supplied = [
        {"index": 4, "start_ms": 8000, "end_ms": 9500, "text": "line 4 says something", "speaker": "Ana"},
        {"index": 5, "start_ms": 10000, "end_ms": 11500, "text": "line 5 says something"},
        {"index": 6, "start_ms": 12000, "end_ms": 13500, "text": "line 6 says something", "speaker": "Ben"},
    ]
    system = tutor_messages(LEARNER, "Film", CUES, 10_000, "Who says line 6?", context_cues=supplied)[0]["content"]
    assert "[00:08] Ana: line 4 says something" in system
    assert "[00:10] line 5 says something" in system
    assert "[00:12] Ben: line 6 says something" in system  # following cue, after the position
    assert system.index("line 4 says") < system.index("line 5 says") < system.index("line 6 says")
    assert "line 3 says" not in system  # in the legacy window at 10 s, but not supplied
    assert "line 7 says" not in system  # neither supplied nor shown


def test_oversized_supplied_context_is_capped_dropping_the_oldest_first():
    supplied = [
        {"index": i, "start_ms": i * 1000, "end_ms": i * 1000 + 500, "text": f"line {i} " + "x" * 200}
        for i in range(100)
    ]
    transcript = supplied_transcript(supplied)
    assert len(transcript.splitlines()) <= CONTEXT_MAX_CUES
    assert len(transcript) <= CONTEXT_MAX_CHARS
    assert "line 99" in transcript  # newest lines survive the cap
    assert "line 0 " not in transcript  # oldest lines go first


def test_a_single_oversized_supplied_cue_is_truncated_not_a_crash():
    transcript = supplied_transcript([{"index": 1, "start_ms": 0, "end_ms": 1, "text": "y" * 50_000}])
    assert len(transcript) <= CONTEXT_MAX_CHARS


def test_window_is_the_last_minute_up_to_now():
    shown = lines_in(recent_transcript(CUES, position_ms=100_000))
    assert shown == set(range(20, 51))  # 40 s … 100 s, the line starting exactly now included


def test_token_cap_keeps_the_newest_lines():
    shown = lines_in(recent_transcript(CUES, position_ms=100_000, max_tokens=40))  # 160 characters
    assert shown and max(shown) == 50 and min(shown) > 20


def test_lines_are_timestamped_and_flattened():
    cues = [{"start_ms": 3_725_000, "text": "Two\nlines"}]
    assert recent_transcript(cues, 3_725_000) == "[1:02:05] Two lines"
    assert clock(65_000) == "01:05"


def test_history_selection_and_question_order():
    history = [{"role": "user" if i % 2 == 0 else "assistant", "content": f"m{i}", "position_ms": 0} for i in range(9)]
    msgs = tutor_messages(LEARNER, "Heist", CUES, 10_000, "Is it rude?", "pulled it off", history)
    assert msgs[0]["role"] == "system" and '"Heist"' in msgs[0]["content"]
    assert [m["content"] for m in msgs[1:-1]] == ["m3", "m4", "m5", "m6", "m7", "m8"]
    assert msgs[-1] == {"role": "user", "content": "Selected: pulled it off\n\nIs it rude?\n\n(Answer in Arabic.)"}


def test_before_any_line():
    system = tutor_messages(LEARNER, "Film", CUES[5:], 1000, "Hi")[0]["content"]
    assert system.rstrip().endswith("(nothing said yet)")
