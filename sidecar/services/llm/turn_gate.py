"""Who gets the provider first: the learner's click, or the deck being built behind it.

A local provider answers one request at a time, so a batch in flight holds it for as long as it
generates — 56 s in the trace that motivated this, and 2635 generated tokens for eight short cards.
A clicked word or a chat answer arriving meanwhile waits behind that batch and can cross the client's
read timeout, which is what a "deck failed" and a 502 on `/cards/single` look like from the app.

So the work a learner is waiting for marks itself here, and the deck waits for a quiet moment before it
starts its next request. Only background work waits: two clicks never queue behind each other.
"""

import asyncio
import logging
from contextlib import asynccontextmanager

log = logging.getLogger(__name__)

STARVATION_LIMIT = 30.0  # seconds background work is held back before it goes ahead anyway


class TurnGate:
    """One per app: the work the learner waits for marks itself, background work waits for it to end."""

    def __init__(self, starvation_limit: float = STARVATION_LIMIT):
        self.starvation_limit = starvation_limit
        self._running = 0
        self._quiet = asyncio.Event()
        self._quiet.set()

    @property
    def running(self) -> int:
        """How many interactive requests are in flight; for tests and diagnostics."""
        return self._running

    @asynccontextmanager
    async def interactive(self):
        """The learner is waiting for this request: background work stands aside until it ends."""
        self._running += 1
        self._quiet.clear()
        try:
            yield
        finally:
            self._running -= 1
            if self._running == 0:
                self._quiet.set()

    async def wait_for_quiet(self):
        """Ask before a background request. Returns once nothing interactive is in flight.

        A learner who keeps clicking holds the deck back, but not for ever: past `starvation_limit`
        the background request goes ahead, so the deck still makes progress.
        """
        if not self._running:
            return
        try:
            await asyncio.wait_for(self._quiet.wait(), self.starvation_limit)
        except asyncio.TimeoutError:
            log.info("background LLM work resumed after waiting %.0fs for the learner", self.starvation_limit)
