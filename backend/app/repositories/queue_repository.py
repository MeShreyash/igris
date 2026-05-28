from __future__ import annotations

from uuid import UUID

from app.domain.events import DomainEvent
from app.redis.client import RedisManager
from app.redis.keys import RedisKeys


class RedisQueueRepository:
    def __init__(self, redis_manager: RedisManager, keys: RedisKeys, stream_maxlen: int) -> None:
        self.redis = redis_manager.client
        self.keys = keys
        self.stream_maxlen = stream_maxlen

    async def publish(self, stream_name: str, event: DomainEvent) -> str:
        return await self.redis.xadd(
            self.keys.stream(stream_name),
            event.model_dump(mode="json"),
            maxlen=self.stream_maxlen,
            approximate=True,
        )

    async def read_group(
        self,
        stream_name: str,
        group_name: str,
        consumer_name: str,
        count: int = 10,
        block_ms: int = 1000,
    ) -> list:
        return await self.redis.xreadgroup(
            group_name=group_name,
            consumer_name=consumer_name,
            streams={self.keys.stream(stream_name): ">"},
            count=count,
            block=block_ms,
        )

    async def ack(self, stream_name: str, group_name: str, message_id: str) -> int:
        return await self.redis.xack(self.keys.stream(stream_name), group_name, message_id)
