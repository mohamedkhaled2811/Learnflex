"""Builds the messages for the "ask the tutor" chat.

Two transcript sources. Legacy (no supplied context): lines up to the playback
position only, so nothing after the position ever reaches the model. Supplied
context: the app-assembled window around the line on screen is used exactly as
given, in supplied order — it may include bounded following cues, and nothing
beyond what was supplied is added.
"""

from services.learner import Learner
from services.prompts import language_name, render_prompt

HISTORY = 6  # earlier messages sent along, so follow-up questions keep their context

# Defensive caps on a supplied context, mirroring the app-side window bound
# (25 preceding cues + anchor + 3 following, drawn in <=6000 characters as
# written out). The app already bounds its window; these only guard a caller
# that does not. Oversized input is truncated, never rejected: the oldest
# lines go first, so the newest — the exchange around the anchor — survives.
CONTEXT_MAX_CUES = 29
CONTEXT_MAX_CHARS = 6000


def clock(ms: int) -> str:
    s = ms // 1000
    return f"{s // 3600}:{s // 60 % 60:02}:{s % 60:02}" if s >= 3600 else f"{s // 60:02}:{s % 60:02}"


def _line(cue: dict) -> str:
    speaker = cue.get("speaker")
    who = f"{speaker}: " if speaker else ""
    return f"[{clock(cue['start_ms'])}] {who}{' '.join(cue['text'].split())}"


def recent_transcript(cues: list[dict], position_ms: int, window_s: int = 60, max_tokens: int = 1500) -> str:
    """Lines that started in the last `window_s` seconds up to `position_ms` (cue time, offset already removed).
    Over `max_tokens` (characters ÷ 4), the newest lines are kept."""
    since = position_ms - window_s * 1000
    heard = [c for c in cues if since <= c["start_ms"] <= position_ms]
    lines, budget = [], max_tokens * 4
    for c in reversed(heard):
        line = _line(c)
        if len(line) + 1 > budget:
            break
        lines.append(line)
        budget -= len(line) + 1
    return "\n".join(reversed(lines))


def supplied_transcript(cues: list[dict]) -> str:
    """The supplied context written out as timestamped lines, in supplied order.

    Capped defensively (see CONTEXT_MAX_CUES / CONTEXT_MAX_CHARS): excess cues,
    and then excess characters, are dropped oldest first; a single line longer
    than the character cap is truncated to the cap.
    """
    lines = [_line(c) for c in list(cues)[-CONTEXT_MAX_CUES:]]
    while len(lines) > 1 and sum(len(line) + 1 for line in lines) - 1 > CONTEXT_MAX_CHARS:
        lines.pop(0)
    if lines and len(lines[0]) > CONTEXT_MAX_CHARS:
        lines[0] = lines[0][:CONTEXT_MAX_CHARS]
    return "\n".join(lines)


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
    context_cues: list[dict] = (),
) -> list[dict]:
    transcript = (
        supplied_transcript(list(context_cues)) if context_cues
        else recent_transcript(cues, position_ms, window_s)
    )
    system = render_prompt(
        "tutor", learner, title=title,
        transcript=transcript or "(nothing said yet)",
    )
    # Small local models answer in the question's language unless reminded right here;
    # a trailing system message instead made llama3.1 return nothing.
    ask = question_text(question, selection) + f"\n\n(Answer in {language_name(learner.native_lang)}.)"
    recent = [{"role": m["role"], "content": m["content"]} for m in list(history)[-HISTORY:]]
    return [{"role": "system", "content": system}, *recent, {"role": "user", "content": ask}]
