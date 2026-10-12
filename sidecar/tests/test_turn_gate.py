"""The turn gate: interactive LLM work holds the provider, background work waits for a quiet moment.

A local provider serves one request at a time, so a deck batch that is in flight blocks everything
behind it. These tests pin the two halves of the rule: a click keeps background work out, and two
clicks never wait for each other.
"""

import asyncio

import pytest

from services.llm import TurnGate


def test_background_work_waits_while_the_learner_is_being_answered():
    async def scenario():
        gate = TurnGate()
        ran = asyncio.Event()

        async def background():
            await gate.wait_for_quiet()
            ran.set()

        task = asyncio.create_task(background())
        async with gate.interactive():
            await asyncio.sleep(0.01)
            assert not ran.is_set()  # the click is in flight, so no batch starts
        await asyncio.wait_for(task, 1)
        assert ran.is_set()  # and once it is answered the deck carries on

    asyncio.run(scenario())


def test_an_idle_gate_never_holds_background_work():
    async def scenario():
        gate = TurnGate()
        await asyncio.wait_for(gate.wait_for_quiet(), 1)

    asyncio.run(scenario())


def test_two_clicks_do_not_wait_for_each_other():
    async def scenario():
        gate = TurnGate()
        hold = asyncio.Event()
        first, second = asyncio.Event(), asyncio.Event()

        async def click(started):
            async with gate.interactive():
                started.set()
                await hold.wait()

        one = asyncio.create_task(click(first))
        await asyncio.wait_for(first.wait(), 1)
        two = asyncio.create_task(click(second))
        await asyncio.wait_for(second.wait(), 1)  # not queued behind the first click
        hold.set()
        await asyncio.wait_for(asyncio.gather(one, two), 1)

    asyncio.run(scenario())


def test_the_gate_is_released_when_a_click_fails():
    async def scenario():
        gate = TurnGate()
        with pytest.raises(ValueError):
            async with gate.interactive():
                raise ValueError("the provider refused")
        assert gate.running == 0
        await asyncio.wait_for(gate.wait_for_quiet(), 1)  # the deck is not left waiting

    asyncio.run(scenario())


def test_background_work_starts_anyway_after_the_starvation_limit():
    """A learner who keeps clicking must not stall the deck forever."""

    async def scenario():
        gate = TurnGate(starvation_limit=0.01)
        async with gate.interactive():
            await asyncio.wait_for(gate.wait_for_quiet(), 1)  # returns by itself

    asyncio.run(scenario())
