from __future__ import annotations

from datetime import datetime
from uuid import UUID, uuid4

from pydantic import BaseModel, Field


class NotificationJob(BaseModel):
    id: UUID = Field(default_factory=uuid4)
    user_id: UUID
    task_id: UUID | None = None
    notification_type: str
    scheduled_for: datetime
    payload: dict = Field(default_factory=dict)
