from __future__ import annotations

from app.repositories.queue_repository import RedisQueueRepository
from app.services.redis_timeline_service import RedisTimelineService


class RescheduleWorker:
    def __init__(
        self,
        queue_repository: RedisQueueRepository,
        timeline_service: RedisTimelineService,
    ) -> None:
        self.queue_repository = queue_repository
        self.timeline_service = timeline_service

    async def handle(self, message_id: str, payload: dict) -> None:
        # Real implementation would acquire a distributed lock, rebuild only the
        # affected user's schedule, then atomically replace the timeline.
        _ = (message_id, payload, self.timeline_service)
