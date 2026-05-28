from __future__ import annotations

from datetime import datetime, time, timedelta, timezone

from app.core.config import settings
from app.domain.task import EnergyLevel, Task, TaskStatus
from app.domain.timeline import DaySchedule, TimeBlock, TimeBlockKind
from app.scheduler.scoring_engine import TaskScoringEngine


class SchedulingEngine:
    def __init__(self, scoring_engine: TaskScoringEngine) -> None:
        self.scoring_engine = scoring_engine

    def rebuild_day(self, *, user_id, date: str, tasks: list[Task], locked_blocks: list[TimeBlock]) -> DaySchedule:
        target_day = datetime.fromisoformat(date).date()
        ranked = [
            (task, self.scoring_engine.score(task))
            for task in tasks
            if task.status != TaskStatus.COMPLETED
        ]
        ranked.sort(key=lambda item: item[1].score, reverse=True)

        blocks: list[TimeBlock] = list(sorted(locked_blocks, key=lambda block: block.start_time))
        for task, _ in ranked:
            if task.is_fixed and any(block.task_id == task.id for block in blocks):
                continue

            placed = self._place_task(target_day=target_day, task=task, existing_blocks=blocks)
            blocks.extend(placed)
            blocks.sort(key=lambda block: block.start_time)

        return DaySchedule(
            user_id=user_id,
            date=date,
            blocks=blocks,
            generated_at=datetime.now(timezone.utc),
        )

    def _place_task(self, *, target_day, task: Task, existing_blocks: list[TimeBlock]) -> list[TimeBlock]:
        preferred_windows = self._windows_for_energy(target_day, task.energy_level)
        for start, end in preferred_windows:
            cursor = start
            for block in [item for item in existing_blocks if item.start_time < end and item.end_time > start]:
                if self._fits(cursor, task.duration, block.start_time):
                    return self._build_task_blocks(task, cursor, task.duration, target_day.isoformat())
                cursor = max(cursor, block.end_time)
            if self._fits(cursor, task.duration, end):
                return self._build_task_blocks(task, cursor, task.duration, target_day.isoformat())
        if task.can_split:
            fallback_start = preferred_windows[-1][0]
            return self._build_task_blocks(
                task,
                fallback_start,
                min(task.duration, max(settings.minimum_split_minutes, task.duration // 2)),
                target_day.isoformat(),
            )
        return []

    def _build_task_blocks(self, task: Task, start_time: datetime, minutes: int, date: str) -> list[TimeBlock]:
        end_time = start_time + timedelta(minutes=minutes)
        blocks = [
            TimeBlock(
                user_id=task.user_id,
                date=date,
                start_time=start_time,
                end_time=end_time,
                task_id=task.id,
                kind=TimeBlockKind.TASK,
            )
        ]
        buffer_minutes = min(task.buffer_time, settings.schedule_buffer_minutes)
        if buffer_minutes > 0:
            blocks.append(
                TimeBlock(
                    user_id=task.user_id,
                    date=date,
                    start_time=end_time,
                    end_time=end_time + timedelta(minutes=buffer_minutes),
                    task_id=None,
                    kind=TimeBlockKind.BUFFER,
                )
            )
        return blocks

    def _windows_for_energy(self, day, energy_level: EnergyLevel) -> list[tuple[datetime, datetime]]:
        morning = (
            datetime.combine(day, time(settings.schedule_day_start_hour, 0), tzinfo=timezone.utc),
            datetime.combine(day, time(settings.high_energy_morning_end_hour, 0), tzinfo=timezone.utc),
        )
        afternoon = (
            datetime.combine(day, time(settings.high_energy_morning_end_hour, 0), tzinfo=timezone.utc),
            datetime.combine(day, time(settings.medium_energy_afternoon_end_hour, 0), tzinfo=timezone.utc),
        )
        evening = (
            datetime.combine(day, time(settings.medium_energy_afternoon_end_hour, 0), tzinfo=timezone.utc),
            datetime.combine(day, time(settings.schedule_day_end_hour, 0), tzinfo=timezone.utc),
        )
        if energy_level == EnergyLevel.HIGH:
            return [morning, afternoon, evening]
        if energy_level == EnergyLevel.MEDIUM:
            return [afternoon, morning, evening]
        return [evening, afternoon, morning]

    @staticmethod
    def _fits(start_time: datetime, duration: int, boundary: datetime) -> bool:
        return start_time + timedelta(minutes=duration) <= boundary
