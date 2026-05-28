from __future__ import annotations

from uuid import UUID

from app.domain.assistant import AssistantMemoryEntry
from app.redis.client import RedisManager
from app.redis.keys import RedisKeys


class RedisAssistantMemoryRepository:
    def __init__(self, redis_manager: RedisManager, keys: RedisKeys) -> None:
        self.redis = redis_manager.client
        self.keys = keys

    async def append(self, entry: AssistantMemoryEntry) -> AssistantMemoryEntry:
        await self.redis.lpush(self.keys.assistant_memory(entry.user_id), entry.model_dump_json())
        await self.redis.ltrim(self.keys.assistant_memory(entry.user_id), 0, 199)
        return entry

    async def list_recent(self, user_id: UUID, limit: int = 20) -> list[AssistantMemoryEntry]:
        raw_entries = await self.redis.lrange(self.keys.assistant_memory(user_id), 0, limit - 1)
        return [AssistantMemoryEntry.model_validate_json(item) for item in reversed(raw_entries)]
