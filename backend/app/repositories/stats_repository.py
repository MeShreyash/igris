from __future__ import annotations

from uuid import UUID

from app.domain.productivity import DailyProductivitySnapshot
from app.redis.client import RedisManager
from app.redis.keys import RedisKeys


class RedisStatsRepository:
    def __init__(self, redis_manager: RedisManager, keys: RedisKeys) -> None:
        self.redis = redis_manager.client
        self.keys = keys

    async def put_daily_snapshot(self, snapshot: DailyProductivitySnapshot) -> DailyProductivitySnapshot:
        await self.redis.hset(
            self.keys.stats_daily(snapshot.user_id, snapshot.date),
            mapping=snapshot.model_dump(mode="json"),
        )
        return snapshot

    async def get_daily_snapshot(self, user_id: UUID, date: str) -> DailyProductivitySnapshot | None:
        payload = await self.redis.hgetall(self.keys.stats_daily(user_id, date))
        if not payload:
            return None
        return DailyProductivitySnapshot.model_validate(payload)
