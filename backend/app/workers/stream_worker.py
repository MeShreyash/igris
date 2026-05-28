from __future__ import annotations

from typing import Any

from app.repositories.queue_repository import RedisQueueRepository


class StreamWorker:
    def __init__(
        self,
        queue_repository: RedisQueueRepository,
        stream_name: str,
        group_name: str,
        consumer_name: str,
    ) -> None:
        self.queue_repository = queue_repository
        self.stream_name = stream_name
        self.group_name = group_name
        self.consumer_name = consumer_name

    async def poll(self) -> list[Any]:
        return await self.queue_repository.read_group(
            stream_name=self.stream_name,
            group_name=self.group_name,
            consumer_name=self.consumer_name,
        )
