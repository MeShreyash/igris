from __future__ import annotations

from datetime import date, datetime, timezone
from uuid import UUID

from app.core.logging import get_logger
from app.domain.timeline import DaySchedule, TimeBlock
from app.models.enums import TimeBlockKind
from app.repositories.timeline_repository import RedisTimelineRepository
from app.repositories.time_block_repository import TimeBlockRepository
from app.schemas.timeline import DayScheduleRead, TimeBlockRead

logger = get_logger(__name__)
SYSTEM_USER_ID = UUID("00000000-0000-0000-0000-000000000001")


class TimelineService:
    def __init__(
        self,
        time_block_repository: TimeBlockRepository,
        redis_timeline_repository: RedisTimelineRepository | None = None,
        user_id: UUID = SYSTEM_USER_ID,
    ) -> None:
        self.time_block_repository = time_block_repository
        self.redis_timeline_repository = redis_timeline_repository
        self.user_id = user_id

    async def get_day_schedule(self, target_date: date) -> DayScheduleRead:
        cached = await self._get_cached_schedule(target_date)
        if cached is not None:
            return self._to_read_schedule(cached)

        schedule = await self.get_persisted_day_schedule(target_date)
        await self.cache_schedule(schedule)
        return schedule

    async def get_persisted_day_schedule(self, target_date: date) -> DayScheduleRead:
        blocks = await self.time_block_repository.list_for_date(target_date)
        return DayScheduleRead(
            date=target_date,
            blocks=[
                TimeBlockRead(
                    id=block.id,
                    task_id=block.task_id,
                    start_time=block.start_time,
                    end_time=block.end_time,
                    kind=block.kind,
                    auto_generated=block.auto_generated,
                    locked=block.locked,
                )
                for block in blocks
            ],
        )

    async def cache_schedules(self, schedules: list[DayScheduleRead]) -> None:
        for schedule in schedules:
            await self.cache_schedule(schedule)

    async def cache_schedule(self, schedule: DayScheduleRead) -> None:
        if self.redis_timeline_repository is None:
            return
        try:
            await self.redis_timeline_repository.replace_schedule(self._to_domain_schedule(schedule))
        except Exception:
            logger.warning(
                "timeline_cache_write_failed",
                exc_info=True,
                extra={"context": {"date": schedule.date.isoformat()}},
            )

    async def _get_cached_schedule(self, target_date: date) -> DaySchedule | None:
        if self.redis_timeline_repository is None:
            return None
        try:
            return await self.redis_timeline_repository.get_schedule(
                self.user_id,
                target_date.isoformat(),
            )
        except Exception:
            logger.warning(
                "timeline_cache_read_failed",
                exc_info=True,
                extra={"context": {"date": target_date.isoformat()}},
            )
            return None

    def _to_domain_schedule(self, schedule: DayScheduleRead) -> DaySchedule:
        return DaySchedule(
            user_id=self.user_id,
            date=schedule.date.isoformat(),
            generated_at=datetime.now(timezone.utc),
            blocks=[
                TimeBlock(
                    id=block.id,
                    user_id=self.user_id,
                    date=schedule.date.isoformat(),
                    task_id=block.task_id,
                    start_time=block.start_time,
                    end_time=block.end_time,
                    kind=block.kind.value,
                    source="scheduler" if block.auto_generated else "manual",
                    auto_generated=block.auto_generated,
                    locked=block.locked,
                )
                for block in schedule.blocks
            ],
        )

    @staticmethod
    def _to_read_schedule(schedule: DaySchedule) -> DayScheduleRead:
        return DayScheduleRead(
            date=date.fromisoformat(schedule.date),
            blocks=[
                TimeBlockRead(
                    id=block.id,
                    task_id=block.task_id,
                    start_time=block.start_time,
                    end_time=block.end_time,
                    kind=TimeBlockKind(block.kind.value),
                    auto_generated=block.auto_generated,
                    locked=block.locked,
                )
                for block in schedule.blocks
            ],
        )
