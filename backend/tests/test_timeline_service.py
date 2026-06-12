from __future__ import annotations

import asyncio
from datetime import datetime, timezone
from uuid import uuid4

from app.domain.timeline import DaySchedule, TimeBlock as RedisTimeBlock
from app.models.enums import TimeBlockKind
from app.models.time_block import TimeBlock
from app.services.timeline_service import SYSTEM_USER_ID, TimelineService


class _SqlTimelineRepository:
    def __init__(self, blocks: list[TimeBlock]) -> None:
        self.blocks = blocks
        self.read_count = 0

    async def list_for_date(self, target_date):
        self.read_count += 1
        return [block for block in self.blocks if block.start_time.date() == target_date]


class _RedisTimelineRepository:
    def __init__(self, schedule: DaySchedule | None = None) -> None:
        self.schedule = schedule
        self.replacements: list[DaySchedule] = []

    async def get_schedule(self, user_id, date):
        return self.schedule

    async def replace_schedule(self, schedule):
        self.schedule = schedule
        self.replacements.append(schedule)
        return schedule


def _sql_block(now: datetime) -> TimeBlock:
    return TimeBlock(
        id=uuid4(),
        task_id=uuid4(),
        start_time=now,
        end_time=now.replace(hour=now.hour + 1),
        kind=TimeBlockKind.TASK,
        auto_generated=True,
        locked=False,
    )


def test_timeline_service_prefers_redis_read_model() -> None:
    now = datetime.now(timezone.utc).replace(hour=9, minute=0, second=0, microsecond=0)
    cached = DaySchedule(
        user_id=SYSTEM_USER_ID,
        date=now.date().isoformat(),
        generated_at=now,
        blocks=[
            RedisTimeBlock(
                user_id=SYSTEM_USER_ID,
                date=now.date().isoformat(),
                start_time=now,
                end_time=now.replace(hour=10),
                kind="TASK",
                auto_generated=True,
                locked=False,
            )
        ],
    )
    sql = _SqlTimelineRepository([])
    redis = _RedisTimelineRepository(cached)

    schedule = asyncio.run(TimelineService(sql, redis).get_day_schedule(now.date()))

    assert len(schedule.blocks) == 1
    assert sql.read_count == 0


def test_timeline_service_backfills_redis_on_cache_miss() -> None:
    now = datetime.now(timezone.utc).replace(hour=9, minute=0, second=0, microsecond=0)
    block = _sql_block(now)
    sql = _SqlTimelineRepository([block])
    redis = _RedisTimelineRepository()

    schedule = asyncio.run(TimelineService(sql, redis).get_day_schedule(now.date()))

    assert schedule.blocks[0].id == block.id
    assert sql.read_count == 1
    assert redis.replacements[0].blocks[0].locked is False


def test_persisted_timeline_read_bypasses_stale_redis() -> None:
    now = datetime.now(timezone.utc).replace(hour=9, minute=0, second=0, microsecond=0)
    block = _sql_block(now)
    cached = DaySchedule(
        user_id=SYSTEM_USER_ID,
        date=now.date().isoformat(),
        generated_at=now,
        blocks=[],
    )
    sql = _SqlTimelineRepository([block])
    redis = _RedisTimelineRepository(cached)

    schedule = asyncio.run(
        TimelineService(sql, redis).get_persisted_day_schedule(now.date())
    )

    assert schedule.blocks[0].id == block.id
    assert sql.read_count == 1
