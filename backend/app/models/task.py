from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime


@dataclass
class Task:
    id: str
    title: str
    duration: int
    actual_time_spent: int
    priority: int
    goal_id: str
    status: str
    scheduled_time: datetime | None
    created_at: datetime
    completed_at: datetime | None
    notification_enabled: bool
    alarm_enabled: bool
