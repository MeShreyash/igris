from __future__ import annotations

from datetime import datetime
from uuid import UUID, uuid4

from pydantic import BaseModel, Field


class AssistantMemoryEntry(BaseModel):
    id: UUID = Field(default_factory=uuid4)
    user_id: UUID
    role: str
    content: str
    created_at: datetime
    tags: list[str] = Field(default_factory=list)
