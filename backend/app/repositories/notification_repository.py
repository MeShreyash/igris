from __future__ import annotations

from uuid import UUID

from app.domain.notification import NotificationJob
from app.redis.client import RedisManager
from app.redis.keys import RedisKeys


class RedisNotificationRepository:
    def __init__(self, redis_manager: RedisManager, keys: RedisKeys) -> None:
        self.redis = redis_manager.client
        self.keys = keys

    async def create(self, job: NotificationJob) -> NotificationJob:
        await self.redis.hset(self.keys.notification(job.id), mapping=job.model_dump(mode="json"))
        return job

    async def get(self, notification_id: UUID) -> NotificationJob | None:
        payload = await self.redis.hgetall(self.keys.notification(notification_id))
        if not payload:
            return None
        return NotificationJob.model_validate(payload)
