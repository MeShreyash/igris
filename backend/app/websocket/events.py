from __future__ import annotations

from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, Field


class RealtimeEnvelope(BaseModel):
    event: str
    user_id: UUID
    created_at: datetime
    payload: dict = Field(default_factory=dict)
