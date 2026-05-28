from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timezone

from app.core.config import settings
from app.domain.task import ProgressState, Task


@dataclass(slots=True)
class ProgressSnapshot:
    state: ProgressState
    buffer_mode: bool
    overflow: bool


class ProgressStateEngine:
    def compute(self, task: Task, *, now: datetime | None = None) -> ProgressSnapshot:
        reference = now or datetime.now(timezone.utc)
        if task.time_spent > task.duration:
            return ProgressSnapshot(
                state=ProgressState.RED,
                buffer_mode=task.time_spent <= task.duration + task.buffer_time,
                overflow=task.time_spent > task.duration + task.buffer_time,
            )

        deadline_warning = False
        if task.deadline is not None:
            total = max((task.deadline - task.created_at).total_seconds(), 1.0)
            remaining = max((task.deadline - reference).total_seconds(), 0.0)
            deadline_warning = (remaining / total) <= settings.yellow_deadline_ratio

        duration_warning = task.time_spent >= int(task.duration * settings.yellow_duration_threshold)
        if deadline_warning or duration_warning:
            return ProgressSnapshot(
                state=ProgressState.YELLOW,
                buffer_mode=False,
                overflow=False,
            )

        return ProgressSnapshot(
            state=ProgressState.GREEN,
            buffer_mode=False,
            overflow=False,
        )
