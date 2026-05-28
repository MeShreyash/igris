from __future__ import annotations

from datetime import datetime
from uuid import UUID, uuid4

from pydantic import BaseModel, Field


class DomainEvent(BaseModel):
    id: UUID = Field(default_factory=uuid4)
    event_type: str
    user_id: UUID
    created_at: datetime
    payload: dict = Field(default_factory=dict)


class RescheduleEvent(DomainEvent):
    reason: str


class TimelineUpdatedEvent(DomainEvent):
    date: str
