from dataclasses import dataclass


@dataclass(frozen=True)
class Learner:
    """Who the cards and answers are written for."""

    native_lang: str  # BCP-47, e.g. "ar"
    target_lang: str  # e.g. "en"
    level: str  # CEFR, "A1" … "C2"
