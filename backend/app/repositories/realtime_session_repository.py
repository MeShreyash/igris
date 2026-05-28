from __future__ import annotations

from uuid import UUID

from app.redis.client import RedisManager
from app.redis.keys import RedisKeys


class RedisRealtimeSessionRepository:
    def __init__(self, redis_manager: RedisManager, keys: RedisKeys) -> None:
        self.redis = redis_manager.client
        self.keys = keys

    async def add_connection(self, user_id: UUID, connection_id: str) -> None:
        await self.redis.sadd(self.keys.ws_sessions(user_id), connection_id)

    async def remove_connection(self, user_id: UUID, connection_id: str) -> None:
        await self.redis.srem(self.keys.ws_sessions(user_id), connection_id)

    async def list_connections(self, user_id: UUID) -> set[str]:
        return set(await self.redis.smembers(self.keys.ws_sessions(user_id)))
