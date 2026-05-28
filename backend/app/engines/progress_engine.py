from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timezone

from app.core.config import settings
from app.models.enums import ProgressState
from app.models.task import Task


@dataclass(slots=True)
class ProgressSnapshot:
    state: ProgressState
    buffer_mode: bool
    overflow: bool


class ProgressEngine:
    def evaluate(self, task: Task, time_spent: int, now: datetime | None = None) -> ProgressSnapshot:
        reference = now or datetime.now(timezone.utc)
        if time_spent > task.duration:
            return ProgressSnapshot(
                state=ProgressState.RED,
                buffer_mode=time_spent <= task.duration + task.buffer_time,
                overflow=time_spent > task.duration + task.buffer_time,
            )

        nearing_deadline = False
        if task.deadline is not None:
            total_seconds = max((task.deadline - task.created_at).total_seconds(), 1.0)
            remaining_seconds = max((task.deadline - reference).total_seconds(), 0.0)
            nearing_deadline = (remaining_seconds / total_seconds) <= settings.yellow_deadline_ratio

        duration_warning = time_spent >= int(task.duration * settings.yellow_duration_threshold)
        if nearing_deadline or duration_warning:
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
