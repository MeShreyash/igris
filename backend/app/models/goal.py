from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime


@dataclass
class Goal:
    id: str
    name: str
    priority: int
    created_at: datetime
