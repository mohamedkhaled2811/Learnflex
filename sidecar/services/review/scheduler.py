"""Spaced repetition with FSRS (the `fsrs` package, Anki's scheduler). We keep its card state as JSON."""

import json
from datetime import datetime, timezone

from fsrs import Card, Rating, Scheduler

RATINGS = ("again", "hard", "good", "easy")
_scheduler = Scheduler()  # defaults: aim for a 90% chance of remembering at each review


def review(state: str | None, rating: str, now: datetime | None = None) -> tuple[str, int, float]:
    """(new state JSON, due as Unix seconds, stability in days) after grading a card. `state` None: never reviewed."""
    card = Card.from_dict(json.loads(state)) if state else Card()
    card, _ = _scheduler.review_card(card, Rating[rating.capitalize()], now or datetime.now(timezone.utc))
    return json.dumps(card.to_dict()), int(card.due.timestamp()), card.stability


def preview(state: str | None, now: datetime | None = None) -> dict[str, int]:
    """Seconds until the card would be due again, for each grade. Changes nothing."""
    now = now or datetime.now(timezone.utc)
    return {r: review(state, r, now)[1] - int(now.timestamp()) for r in RATINGS}
