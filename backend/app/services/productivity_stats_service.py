from __future__ import annotations

from app.domain.productivity import DailyProductivitySnapshot
from app.repositories.stats_repository import RedisStatsRepository


class ProductivityStatsService:
    def __init__(self, repository: RedisStatsRepository) -> None:
        self.repository = repository

    async def save_daily_snapshot(self, snapshot: DailyProductivitySnapshot) -> DailyProductivitySnapshot:
        return await self.repository.put_daily_snapshot(snapshot)

    async def get_daily_snapshot(self, user_id, date: str) -> DailyProductivitySnapshot | None:
        return await self.repository.get_daily_snapshot(user_id, date)
