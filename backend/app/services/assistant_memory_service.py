from __future__ import annotations

from uuid import UUID

from app.domain.assistant import AssistantMemoryEntry
from app.repositories.assistant_memory_repository import RedisAssistantMemoryRepository


class AssistantMemoryService:
    def __init__(self, repository: RedisAssistantMemoryRepository) -> None:
        self.repository = repository

    async def remember(self, entry: AssistantMemoryEntry) -> AssistantMemoryEntry:
        return await self.repository.append(entry)

    async def recall(self, user_id: UUID, limit: int = 20) -> list[AssistantMemoryEntry]:
        return await self.repository.list_recent(user_id, limit)
