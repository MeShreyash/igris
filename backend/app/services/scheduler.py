from __future__ import annotations

from dataclasses import dataclass
from datetime import date, datetime, time, timedelta, timezone

from app.core.config import settings
from app.models.enums import TaskStatus, TaskType
from app.models.task import Task


@dataclass
class PlanningWindow:
    start: datetime
    end: datetime
    kind: str


def parse_clock(value: str) -> time:
    hour, minute = (int(part) for part in value.split(":"))
    return time(hour=hour, minute=minute)


def combine_day(plan_date: date, clock_value: str) -> datetime:
    return datetime.combine(plan_date, parse_clock(clock_value), tzinfo=timezone.utc)


def build_available_windows(
    plan_date: date,
    sleep_start: str,
    sleep_end: str,
    job_start: str,
    job_end: str,
) -> list[PlanningWindow]:
    morning_start = combine_day(plan_date, sleep_end)
    morning_end = combine_day(plan_date, job_start)
    evening_start = combine_day(plan_date, job_end)
    evening_end = combine_day(plan_date, sleep_start)

    windows: list[PlanningWindow] = []
    if morning_start < morning_end:
        windows.append(PlanningWindow(start=morning_start, end=morning_end, kind="morning"))
    if evening_start < evening_end:
        windows.append(PlanningWindow(start=evening_start, end=evening_end, kind="evening"))
    return windows


def deadline_score(task: Task, reference: datetime) -> float:
    if task.deadline is None:
        return 0.2
    hours_remaining = max((task.deadline - reference).total_seconds() / 3600, 1)
    return min(5.0, 120 / hours_remaining)


def compute_task_score(task: Task, reference: datetime) -> float:
    goal_priority = getattr(task.goal, "priority", 3)
    return (
        (goal_priority * 3.0)
        + (task.priority * 2.5)
        + (task.importance_score * 2.0)
        + deadline_score(task, reference)
    )


def rank_tasks(tasks: list[Task], reference: datetime) -> list[Task]:
    eligible = [task for task in tasks if task.status in {TaskStatus.pending, TaskStatus.partial, TaskStatus.in_progress}]
    return sorted(eligible, key=lambda task: compute_task_score(task, reference), reverse=True)


def preferred_window(task: Task) -> str:
    if task.task_type == TaskType.deep_work:
        return "morning"
    if task.task_type == TaskType.light_work:
        return "evening"
    return "morning"


def productive_cap() -> int:
    return settings.max_productive_minutes_per_day


def next_start_with_buffer(current: datetime, buffer_minutes: int) -> datetime:
    return current + timedelta(minutes=buffer_minutes)
