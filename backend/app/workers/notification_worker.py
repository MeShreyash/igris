from __future__ import annotations

from app.repositories.queue_repository import RedisQueueRepository


class NotificationWorker:
    def __init__(self, queue_repository: RedisQueueRepository) -> None:
        self.queue_repository = queue_repository

    async def handle(self, message_id: str, payload: dict) -> None:
        _ = (message_id, payload)
