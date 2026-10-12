"""Builds the messages for the "ask the tutor" chat. Spoiler-safe: no line after the playback position
ever reaches the model."""

from services.learner import Learner
from services.prompts import language_name, render_prompt

HISTORY = 6  # earlier messages sent along, so follow-up questions keep their context


def clock(ms: int) -> str:
    s = ms // 1000
    return f"{s // 3600}:{s // 60 % 60:02}:{s % 60:02}" if s >= 3600 else f"{s // 60:02}:{s % 60:02}"


def recent_transcript(cues: list[dict], position_ms: int, window_s: int = 60, max_tokens: int = 1500) -> str:
    """Lines that started in the last `window_s` seconds up to `position_ms` (cue time, offset already removed).
    Over `max_tokens` (characters ÷ 4), the newest lines are kept."""
    since = position_ms - window_s * 1000
    heard = [c for c in cues if since <= c["start_ms"] <= position_ms]
    lines, budget = [], max_tokens * 4
    for c in reversed(heard):
        line = f"[{clock(c['start_ms'])}] {' '.join(c['text'].split())}"
        if len(line) + 1 > budget:
            break
        lines.append(line)
        budget -= len(line) + 1
    return "\n".join(reversed(lines))


def question_text(question: str, selection: str | None) -> str:
    """The question as stored in the chat history: with the selected words, if any."""
    return f"Selected: {selection}\n\n{question}" if selection else question


def tutor_messages(
    learner: Learner,
    title: str,
    cues: list[dict],
    position_ms: int,
    question: str,
    selection: str | None = None,
    history: list[dict] = (),
    window_s: int = 60,
) -> list[dict]:
    system = render_prompt(
        "tutor", learner, title=title,
        transcript=recent_transcript(cues, position_ms, window_s) or "(nothing said yet)",
    )
    # Small local models answer in the question's language unless reminded right here;
    # a trailing system message instead made llama3.1 return nothing.
    ask = question_text(question, selection) + f"\n\n(Answer in {language_name(learner.native_lang)}.)"
    recent = [{"role": m["role"], "content": m["content"]} for m in list(history)[-HISTORY:]]
    return [{"role": "system", "content": system}, *recent, {"role": "user", "content": ask}]
