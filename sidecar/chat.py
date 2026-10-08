"""Chat context builder (SPEC › Ask anytime). Deterministic, and spoiler-safe:
no cue that starts after the playback position ever reaches the model."""

from pathlib import Path

from cards import LANGUAGE_NAMES

CHAT_PROMPT = (Path(__file__).parent / "prompts/chat.txt").read_text()
HISTORY = 6


def stamp(ms: int) -> str:
    s = ms // 1000
    return f"{s // 3600}:{s // 60 % 60:02}:{s % 60:02}" if s >= 3600 else f"{s // 60:02}:{s % 60:02}"


def transcript(cues: list[dict], position_ms: int, window_s: int = 60, max_tokens: int = 1500) -> str:
    """Lines that started in the last `window_s` seconds up to `position_ms` (cue time, offset
    already removed), newest kept first when over `max_tokens` (estimated as characters / 4)."""
    since = position_ms - window_s * 1000
    heard = [c for c in cues if since <= c["start_ms"] <= position_ms]
    lines, budget = [], max_tokens * 4
    for c in reversed(heard):
        line = f"[{stamp(c['start_ms'])}] {' '.join(c['text'].split())}"
        if len(line) + 1 > budget:
            break
        lines.append(line)
        budget -= len(line) + 1
    return "\n".join(reversed(lines))


def build_messages(
    cues: list[dict],
    position_ms: int,
    title: str,
    question: str,
    profile: dict,
    history: list[dict] = (),
    selection: str | None = None,
    window_s: int = 60,
) -> list[dict]:
    native_name = LANGUAGE_NAMES.get(profile["native_lang"], profile["native_lang"])
    system = CHAT_PROMPT.format(
        target_name=LANGUAGE_NAMES.get(profile["target_lang"], profile["target_lang"]),
        native_name=native_name,
        level=profile["level"],
        title=title,
        transcript=transcript(cues, position_ms, window_s) or "(nothing said yet)",
    )
    ask = f"Selected: {selection}\n\n{question}" if selection else question
    # Small local models answer in the question's language unless reminded right here;
    # a trailing system message instead made llama3.1 return nothing.
    ask += f"\n\n(Answer in {native_name}.)"
    recent = [{"role": m["role"], "content": m["content"]} for m in list(history)[-HISTORY:]]
    return [{"role": "system", "content": system}, *recent, {"role": "user", "content": ask}]
