from __future__ import annotations

from dataclasses import dataclass
from datetime import date, datetime, time, timedelta, timezone

from app.core.config import settings
from app.engines.scoring_engine import ScoreBreakdown, ScoringEngine
from app.models.enums import EnergyLevel, TaskStatus, TimeBlockKind
from app.models.task import Task
from app.models.time_block import TimeBlock


@dataclass(slots=True)
class SchedulableTask:
    task: Task
    score: ScoreBreakdown


class SchedulingEngine:
    def __init__(self, scoring_engine: ScoringEngine) -> None:
        self.scoring_engine = scoring_engine

    def build_schedule(
        self,
        *,
        tasks: list[Task],
        locked_blocks: list[TimeBlock],
        target_date: date,
        horizon_days: int,
    ) -> list[TimeBlock]:
        days = [target_date + timedelta(days=offset) for offset in range(horizon_days)]
        locked_by_day: dict[date, list[TimeBlock]] = {day: [] for day in days}
        for block in locked_blocks:
            locked_by_day.setdefault(block.start_time.date(), []).append(block)

        pinned_candidates = [
            SchedulableTask(task=task, score=self.scoring_engine.score_task(task))
            for task in tasks
            if task.status not in {TaskStatus.COMPLETED, TaskStatus.SKIPPED}
            and task.today_order is not None
        ]
        pinned_candidates.sort(key=lambda item: (item.task.today_order or 0, -item.score.score))

        candidates = [
            SchedulableTask(task=task, score=self.scoring_engine.score_task(task))
            for task in tasks
            if task.status not in {TaskStatus.COMPLETED, TaskStatus.SKIPPED}
            and task.today_order is None
        ]
        candidates.sort(
            key=lambda item: (
                item.task.queue_order if item.task.queue_order is not None else 10_000,
                -item.score.score,
            )
        )

        schedulables = [*pinned_candidates, *candidates]

        generated_blocks: list[TimeBlock] = []
        for item in schedulables:
            if item.task.is_fixed and any(block.task_id == item.task.id for block in locked_blocks):
                continue
            remaining_minutes = item.task.duration
            candidate_days = [target_date] if item.task.today_order is not None else days
            for day in candidate_days:
                segments = self._preferred_segments(day, item.task.energy_level)
                busy = sorted(
                    [block for block in generated_blocks if block.start_time.date() == day]
                    + locked_by_day.get(day, []),
                    key=lambda block: block.start_time,
                )
                free_windows = self._free_windows_for_day(day, busy, segments)
                for start_time, end_time in free_windows:
                    if remaining_minutes <= 0:
                        break
                    available_minutes = int((end_time - start_time).total_seconds() // 60)
                    if available_minutes <= 0:
                        continue
                    if remaining_minutes <= available_minutes:
                        generated_blocks.extend(
                            self._create_task_and_buffer_blocks(
                                task=item.task,
                                start_time=start_time,
                                minutes=remaining_minutes,
                                lock=item.task.is_fixed,
                            )
                        )
                        remaining_minutes = 0
                        break
                    if item.task.can_split and available_minutes >= settings.minimum_split_minutes:
                        chunk_minutes = min(available_minutes, remaining_minutes)
                        generated_blocks.extend(
                            self._create_task_and_buffer_blocks(
                                task=item.task,
                                start_time=start_time,
                                minutes=chunk_minutes,
                                lock=item.task.is_fixed,
                            )
                        )
                        remaining_minutes -= chunk_minutes
                if remaining_minutes <= 0:
                    break
            item.task.reschedule_count += 1
        return generated_blocks

    def _preferred_segments(self, day: date, energy_level: EnergyLevel) -> list[tuple[datetime, datetime]]:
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

    def _free_windows_for_day(
        self,
        day: date,
        busy_blocks: list[TimeBlock],
        preferred_segments: list[tuple[datetime, datetime]],
    ) -> list[tuple[datetime, datetime]]:
        windows: list[tuple[datetime, datetime]] = []
        for segment_start, segment_end in preferred_segments:
            cursor = segment_start
            for block in [block for block in busy_blocks if block.start_time < segment_end and block.end_time > segment_start]:
                if block.start_time > cursor:
                    windows.append((cursor, min(block.start_time, segment_end)))
                cursor = max(cursor, block.end_time)
            if cursor < segment_end:
                windows.append((cursor, segment_end))
        return windows

    def _create_task_and_buffer_blocks(
        self,
        *,
        task: Task,
        start_time: datetime,
        minutes: int,
        lock: bool,
    ) -> list[TimeBlock]:
        task_end = start_time + timedelta(minutes=minutes)
        blocks = [
            TimeBlock(
                task_id=task.id,
                start_time=start_time,
                end_time=task_end,
                kind=TimeBlockKind.TASK,
                auto_generated=True,
                locked=lock,
            )
        ]
        buffer_end = task_end + timedelta(minutes=min(task.buffer_time, settings.schedule_buffer_minutes))
        if buffer_end > task_end:
            blocks.append(
                TimeBlock(
                    task_id=None,
                    start_time=task_end,
                    end_time=buffer_end,
                    kind=TimeBlockKind.BUFFER,
                    auto_generated=True,
                    locked=False,
                )
            )
        return blocks
