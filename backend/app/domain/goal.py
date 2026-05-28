from __future__ import annotations

from datetime import datetime
from typing import Any
from uuid import UUID, uuid4

from pydantic import BaseModel, Field


class Goal(BaseModel):
    id: UUID = Field(default_factory=uuid4)
    user_id: UUID
    name: str
    priority: int = Field(ge=1, le=5)
    created_at: datetime
    updated_at: datetime
    metadata: dict[str, Any] = Field(default_factory=dict)
