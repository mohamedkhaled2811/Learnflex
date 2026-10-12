import pytest

from conftest import LEARNER
from services.tutor.tutor_prompt import clock, recent_transcript, tutor_messages

# One line every 2 s for 10 minutes; each text names its own index so leaks are easy to spot.
CUES = [{"index": i, "start_ms": i * 2000, "end_ms": i * 2000 + 1500, "text": f"line {i} says something"} for i in range(300)]


def lines_in(text: str) -> set[int]:
    return {int(w.split()[2]) for w in text.splitlines() if w.startswith("[")} if text else set()


@pytest.mark.parametrize("position_ms", range(0, 600_000, 777))
def test_spoiler_rule_no_cue_after_the_position(position_ms):
    """Fails if any cue that starts after the current position gets into the prompt."""
    system = tutor_messages(LEARNER, "Film", CUES, position_ms, "What did he say?")[0]["content"]
    for i in range(300):
        if CUES[i]["start_ms"] > position_ms:
            assert f"line {i} says" not in system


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
