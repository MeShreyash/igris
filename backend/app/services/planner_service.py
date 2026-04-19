from __future__ import annotations

from datetime import datetime, timedelta, timezone

from sqlalchemy import delete, select
from sqlalchemy.orm import Session, selectinload

from app.core.config import settings
from app.models.daily_plan import DailyPlan, ScheduleBlock
from app.models.enums import TaskStatus
from app.models.task import Task
from app.models.user import User
from app.schemas.planner import DayPlanRequest, DayPlanResponse, RescheduleRequest, ScheduleBlockRead
from app.services.scheduler import (
    build_available_windows,
    next_start_with_buffer,
    preferred_window,
    productive_cap,
    rank_tasks,
)


class PlannerService:
    def __init__(self, db: Session) -> None:
        self.db = db

    def plan_day(self, user: User, payload: DayPlanRequest) -> DayPlanResponse:
        tasks = self._fetch_tasks_for_planning(user.id)
        return self._generate_plan(
            user_id=user.id,
            plan_date=payload.plan_date,
            tasks=tasks,
            sleep_start=payload.sleep_start or settings.default_sleep_start,
            sleep_end=payload.sleep_end or settings.default_sleep_end,
            job_start=payload.job_start or settings.default_job_start,
            job_end=payload.job_end or settings.default_job_end,
            buffer_minutes=payload.buffer_minutes or settings.default_buffer_minutes,
        )

    def reschedule_day(self, user: User, payload: RescheduleRequest) -> DayPlanResponse:
        tasks = self._fetch_tasks_for_planning(user.id)
        carry_task_ids = set(payload.carry_over_task_ids)

        filtered_tasks: list[Task] = []
        for task in tasks:
            is_incomplete = task.status in {TaskStatus.partial, TaskStatus.in_progress}
            is_explicit_carry = task.id in carry_task_ids
            is_backlog = (
                payload.include_backlog and task.deadline and task.deadline < datetime.now(timezone.utc)
            )
            if is_incomplete or is_explicit_carry or is_backlog or task.status == TaskStatus.pending:
                filtered_tasks.append(task)

        return self._generate_plan(
            user_id=user.id,
            plan_date=payload.plan_date,
            tasks=filtered_tasks,
            sleep_start=settings.default_sleep_start,
            sleep_end=settings.default_sleep_end,
            job_start=settings.default_job_start,
            job_end=settings.default_job_end,
            buffer_minutes=payload.buffer_minutes or settings.default_buffer_minutes,
        )

    def _generate_plan(
        self,
        user_id,
        plan_date,
        tasks: list[Task],
        sleep_start: str,
        sleep_end: str,
        job_start: str,
        job_end: str,
        buffer_minutes: int,
    ) -> DayPlanResponse:
        reference = datetime.now(timezone.utc)
        ranked_tasks = rank_tasks(tasks, reference)
        windows = build_available_windows(plan_date, sleep_start, sleep_end, job_start, job_end)
        productive_limit = productive_cap()

        self.db.execute(
            delete(DailyPlan).where(DailyPlan.user_id == user_id, DailyPlan.plan_date == plan_date)
        )
        self.db.commit()

        plan = DailyPlan(user_id=user_id, plan_date=plan_date, productive_minutes=0, overload_detected=False)
        self.db.add(plan)
        self.db.flush()

        allocations: list[ScheduleBlock] = []
        productive_minutes = 0
        unscheduled_tasks: list[Task] = []

        for task in ranked_tasks:
            remaining = max(task.duration_minutes - task.completed_minutes, 15)
            target_window = preferred_window(task)
            allocated = False

            ordered_windows = sorted(windows, key=lambda window: window.kind != target_window)
            for window in ordered_windows:
                start_time = window.start
                if allocations:
                    overlapping_allocations = [block for block in allocations if block.start_time >= window.start and block.end_time <= window.end]
                    if overlapping_allocations:
                        start_time = next_start_with_buffer(overlapping_allocations[-1].end_time, buffer_minutes)

                if productive_minutes + remaining > productive_limit:
                    unscheduled_tasks.append(task)
                    break

                end_time = start_time + timedelta(minutes=remaining)
                if end_time <= window.end:
                    block = ScheduleBlock(
                        plan_id=plan.id,
                        task_id=task.id,
                        title=task.title,
                        start_time=start_time,
                        end_time=end_time,
                        kind="task",
                    )
                    allocations.append(block)
                    productive_minutes += remaining
                    allocated = True
                    break

            if not allocated and task not in unscheduled_tasks:
                unscheduled_tasks.append(task)

        alerts = self._build_alerts(plan_date, productive_minutes, unscheduled_tasks)
        plan.productive_minutes = productive_minutes
        plan.overload_detected = bool(unscheduled_tasks)
        if alerts:
            plan.notes = " | ".join(alerts)

        for block in allocations:
            self.db.add(block)

        self.db.add(plan)
        self.db.commit()
        self.db.refresh(plan)

        blocks = [
            ScheduleBlockRead(
                id=block.id,
                task_id=block.task_id,
                title=block.title,
                start_time=block.start_time,
                end_time=block.end_time,
                kind=block.kind,
            )
            for block in sorted(allocations, key=lambda item: item.start_time)
        ]
        return DayPlanResponse(
            plan_date=plan_date,
            productive_minutes=productive_minutes,
            overload_detected=plan.overload_detected,
            alerts=alerts,
            blocks=blocks,
        )

    def _build_alerts(self, plan_date, productive_minutes: int, unscheduled_tasks: list[Task]) -> list[str]:
        alerts: list[str] = []
        if productive_minutes >= settings.max_productive_minutes_per_day:
            alerts.append("Today has reached the productive-hours limit.")
        if unscheduled_tasks:
            alerts.append("Tomorrow is overloaded.")

            goal_names = sorted({task.goal.name for task in unscheduled_tasks if task.goal})
            if goal_names:
                alerts.append(f"You are falling behind on {goal_names[0]}.")

        overdue_count = sum(1 for task in unscheduled_tasks if task.deadline and task.deadline.date() <= plan_date)
        if overdue_count >= 3:
            alerts.append("Backlog accumulation is rising across upcoming deadlines.")
        return alerts

    def _fetch_tasks_for_planning(self, user_id) -> list[Task]:
        return list(
            self.db.scalars(
                select(Task)
                .where(Task.user_id == user_id)
                .options(selectinload(Task.goal))
                .order_by(Task.deadline)
            ).all()
        )
