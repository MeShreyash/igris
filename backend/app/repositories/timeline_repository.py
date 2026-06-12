from __future__ import annotations

from datetime import datetime, timezone
from uuid import UUID

from app.domain.timeline import DaySchedule, TimeBlock
from app.redis.client import RedisManager
from app.redis.keys import RedisKeys


class RedisTimelineRepository:
    def __init__(self, redis_manager: RedisManager, keys: RedisKeys) -> None:
        self.redis_manager = redis_manager
        self.keys = keys

    async def get_schedule(self, user_id: UUID, date: str) -> DaySchedule | None:
        return await self.redis_manager.execute(
            lambda _: self._get_schedule(user_id, date),
            operation="timeline_get",
        )

    async def _get_schedule(self, user_id: UUID, date: str) -> DaySchedule | None:
        redis = self.redis_manager.client
        revision_raw = await redis.get(self.keys.schedule_revision(user_id, date))
        block_ids = await redis.zrange(self.keys.timeline(user_id, date), 0, -1)
        if not block_ids and revision_raw is None:
            return None

        async with redis.pipeline(transaction=False) as pipe:
            for block_id in block_ids:
                await pipe.hget(self.keys.timeline_blocks(user_id, date), block_id)
            raw_blocks = await pipe.execute()

        blocks = [TimeBlock.model_validate_json(raw) for raw in raw_blocks if raw]
        return DaySchedule(
            user_id=user_id,
            date=date,
            blocks=blocks,
            generated_at=datetime.now(timezone.utc),
            revision=int(revision_raw or 0),
        )

    async def replace_schedule(self, schedule: DaySchedule) -> DaySchedule:
        return await self.redis_manager.execute(
            lambda _: self._replace_schedule(schedule),
            operation="timeline_replace",
        )

    async def _replace_schedule(self, schedule: DaySchedule) -> DaySchedule:
        redis = self.redis_manager.client
        timeline_key = self.keys.timeline(schedule.user_id, schedule.date)
        blocks_key = self.keys.timeline_blocks(schedule.user_id, schedule.date)
        revision_key = self.keys.schedule_revision(schedule.user_id, schedule.date)

        async with redis.pipeline(transaction=True) as pipe:
            await pipe.delete(timeline_key)
            await pipe.delete(blocks_key)
            if schedule.blocks:
                await pipe.hset(
                    blocks_key,
                    mapping={str(block.id): block.model_dump_json() for block in schedule.blocks},
                )
                await pipe.zadd(
                    timeline_key,
                    {
                        str(block.id): block.start_time.timestamp()
                        for block in schedule.blocks
                    },
                )
            await pipe.incr(revision_key)
            results = await pipe.execute()

        schedule.revision = int(results[-1])
        schedule.generated_at = datetime.now(timezone.utc)
        return schedule
