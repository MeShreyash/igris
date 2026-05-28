from __future__ import annotations

from app.domain.notification import NotificationJob
from app.repositories.notification_repository import RedisNotificationRepository


class NotificationJobService:
    def __init__(self, repository: RedisNotificationRepository) -> None:
        self.repository = repository

    async def create_job(self, job: NotificationJob) -> NotificationJob:
        return await self.repository.create(job)
