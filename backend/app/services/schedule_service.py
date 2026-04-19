from __future__ import annotations

from datetime import date, datetime, timezone

from app.schemas.planner import ScheduleResponse
from app.schemas.task import TaskRead
from app.storage.memory_store import MemoryStore


class ScheduleService:
    def __init__(self, store: MemoryStore) -> None:
        self.store = store

    def get_schedule(self, target_date: date | None = None) -> ScheduleResponse:
        if target_date is None:
            target_date = datetime.now(timezone.utc).date()

        tasks = sorted(
            [
                task
                for task in self.store.tasks.values()
                if task.scheduled_time is not None
                and task.scheduled_time.date() == target_date
            ],
            key=lambda task: (task.scheduled_time, -task.priority),
        )
        return ScheduleResponse(
            date=target_date,
            tasks=[TaskRead.model_validate(task) for task in tasks],
            total_tasks=len(tasks),
            total_duration=sum(task.duration for task in tasks),
        )

    def get_all_scheduled(self) -> list[TaskRead]:
        tasks = sorted(
            [task for task in self.store.tasks.values() if task.scheduled_time is not None],
            key=lambda task: (task.scheduled_time, -task.priority),
        )
        return [TaskRead.model_validate(task) for task in tasks]
