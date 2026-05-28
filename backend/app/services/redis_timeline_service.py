from __future__ import annotations

from datetime import datetime, timezone
from uuid import UUID

from app.core.config import settings
from app.domain.events import TimelineUpdatedEvent
from app.domain.timeline import DaySchedule
from app.repositories.queue_repository import RedisQueueRepository
from app.repositories.timeline_repository import RedisTimelineRepository


class RedisTimelineService:
    def __init__(
        self,
        timeline_repository: RedisTimelineRepository,
        queue_repository: RedisQueueRepository,
    ) -> None:
        self.timeline_repository = timeline_repository
        self.queue_repository = queue_repository

    async def get_schedule(self, user_id: UUID, date: str) -> DaySchedule | None:
        return await self.timeline_repository.get_schedule(user_id, date)

    async def replace_schedule(self, schedule: DaySchedule) -> DaySchedule:
        saved = await self.timeline_repository.replace_schedule(schedule)
        await self.queue_repository.publish(
            settings.reschedule_stream,
            TimelineUpdatedEvent(
                event_type="timeline.updated",
                user_id=schedule.user_id,
                created_at=datetime.now(timezone.utc),
                payload={"revision": schedule.revision},
                date=schedule.date,
            ),
        )
        return saved
