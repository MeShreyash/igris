from __future__ import annotations

import asyncio
from datetime import datetime, timezone
from uuid import uuid4

from app.domain.timeline import DaySchedule
from app.redis.keys import RedisKeys
from app.repositories.timeline_repository import RedisTimelineRepository


class _RedisManager:
    async def execute(self, operation_callable, *, operation):
        assert operation in {"timeline_get", "timeline_replace"}
        return await operation_callable(object())


def test_timeline_repository_passes_redis_execute_client_argument() -> None:
    repository = RedisTimelineRepository(_RedisManager(), RedisKeys("test"))
    schedule = DaySchedule(
        user_id=uuid4(),
        date="2026-06-12",
        generated_at=datetime.now(timezone.utc),
        blocks=[],
    )

    async def get_schedule(*_):
        return schedule

    async def replace_schedule(value):
        return value

    repository._get_schedule = get_schedule  # type: ignore[method-assign]
    repository._replace_schedule = replace_schedule  # type: ignore[method-assign]

    assert asyncio.run(repository.get_schedule(schedule.user_id, schedule.date)) is schedule
    assert asyncio.run(repository.replace_schedule(schedule)) is schedule
