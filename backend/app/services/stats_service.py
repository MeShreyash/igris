from __future__ import annotations

from collections import defaultdict
from datetime import date, datetime, timedelta, timezone

from app.repositories.goal_repository import GoalRepository
from app.repositories.task_repository import TaskRepository
from app.schemas.stats import (
    GoalAlignmentItem,
    MvpExecution,
    MvpGoalInput,
    MvpProgress,
    MvpQuality,
    MvpStatsRequest,
    MvpStatsResponse,
    MvpStrategy,
    MvpSummary,
    MvpTaskInput,
    MvpTrendPoint,
)


class StatsService:
    def __init__(
        self,
        task_repository: TaskRepository,
        goal_repository: GoalRepository,
    ) -> None:
        self.task_repository = task_repository
        self.goal_repository = goal_repository

    async def build_mvp_stats(self, payload: MvpStatsRequest) -> MvpStatsResponse:
        tasks = self._normalize_tasks(payload.tasks or await self._tasks_from_db())
        goals = payload.goals or await self._goals_from_db()
        now = datetime.now(timezone.utc)
        today = now.date()

        today_tasks = [task for task in tasks if self._is_planned_for_today(task, today)]
        tasks_planned = len(today_tasks)
        completed_today = [task for task in today_tasks if task.status == "completed"]
        skipped_today = [task for task in today_tasks if task.status == "skipped"]
        tasks_completed = len(completed_today)
        skipped_tasks = len(skipped_today)

        total_actual = sum(task.actual_time_spent for task in today_tasks if task.actual_time_spent > 0)
        total_planned = sum(task.duration for task in today_tasks)
        completed_minutes = sum(
            task.actual_time_spent if task.actual_time_spent > 0 else task.duration
            for task in completed_today
        )
        completion_rate = self._percentage(tasks_completed, tasks_planned)
        skip_rate = self._percentage(skipped_tasks, tasks_planned)
        spillover_rate = self._percentage(tasks_planned - tasks_completed, tasks_planned)

        high_priority_tasks = [task for task in today_tasks if self._is_high_priority(task.priority)]
        completed_high_priority_tasks = [
            task for task in high_priority_tasks if task.status == "completed"
        ]
        high_priority_completion_rate = self._percentage(
            len(completed_high_priority_tasks),
            len(high_priority_tasks),
        )

        active_days = {
            task.completed_at.date()
            for task in tasks
            if task.completed_at is not None and task.status == "completed"
        }
        streak = min(len(active_days), 7)

        focus_minutes = sum(
            task.actual_time_spent
            for task in today_tasks
            if task.actual_time_spent > 0 and task.is_deep_work
        )
        efficiency_score = round((total_actual / total_planned), 2) if total_planned else 0.0
        focus_score = min((focus_minutes / 240) * 100, 100) if focus_minutes else 0.0
        productivity_score = round(
            min(
                (completion_rate * 0.45)
                + (high_priority_completion_rate * 0.25)
                + (min(efficiency_score, 1.0) * 100 * 0.15)
                + (focus_score * 0.15),
                100,
            )
        )

        total_time = sum(task.actual_time_spent for task in today_tasks if task.actual_time_spent > 0)
        high_value_time = sum(
            task.actual_time_spent
            for task in today_tasks
            if self._is_high_priority(task.priority) and task.actual_time_spent > 0
        )
        high_value_work_ratio = (
            round((high_value_time / total_time) * 100, 2) if total_time else 0.0
        )

        aligned_tasks = [task for task in today_tasks if task.has_goal]
        goal_alignment_rate = self._percentage(len(aligned_tasks), len(today_tasks))
        time_by_goal: dict[str, int] = defaultdict(int)
        for task in today_tasks:
            if task.has_goal:
                time_by_goal[task.goal_id] += task.actual_time_spent

        goal_alignment = [
            GoalAlignmentItem(
                goal_id=goal.id,
                goal_name=goal.name,
                percent=round((time_by_goal[goal.id] / total_time) * 100, 2) if total_time else 0.0,
            )
            for goal in goals
        ]

        current_week_start = now - timedelta(days=7)
        last_week_start = now - timedelta(days=14)
        current_week_tasks = [
            task
            for task in tasks
            if task.completed_at is not None and task.completed_at >= current_week_start
        ]
        last_week_tasks = [
            task
            for task in tasks
            if task.completed_at is not None and last_week_start <= task.completed_at < current_week_start
        ]

        current_week_completed = len(current_week_tasks)
        last_week_completed = len(last_week_tasks)
        current_week_focus = sum(
            task.actual_time_spent for task in current_week_tasks if task.is_deep_work
        )
        last_week_focus = sum(
            task.actual_time_spent for task in last_week_tasks if task.is_deep_work
        )
        current_week_planned = sum(task.duration for task in current_week_tasks)
        last_week_planned = sum(task.duration for task in last_week_tasks)
        current_week_efficiency = (
            sum(task.actual_time_spent for task in current_week_tasks) / current_week_planned
            if current_week_planned
            else 0.0
        )
        last_week_efficiency = (
            sum(task.actual_time_spent for task in last_week_tasks) / last_week_planned
            if last_week_planned
            else 0.0
        )

        weekly_change = 0.0
        if last_week_completed > 0:
            weekly_change = ((current_week_completed - last_week_completed) / last_week_completed) * 100
        elif current_week_completed > 0:
            weekly_change = 100.0

        schedule_stability = sum(task.reschedule_count for task in today_tasks)
        overflow_count: int | None = None
        overload_status = self._build_overload_status(
            planned_minutes=total_planned,
            tasks_planned=tasks_planned,
            skip_rate=skip_rate,
            schedule_stability=schedule_stability,
            overflow_count=overflow_count,
        )

        insights = self._build_insights(
            tasks_planned=tasks_planned,
            completion_rate=completion_rate,
            high_priority_completion_rate=high_priority_completion_rate,
            skip_rate=skip_rate,
            focus_minutes=focus_minutes,
            total_planned_minutes=total_planned,
            overload_status=overload_status,
            average_duration=round(total_planned / tasks_planned, 2) if tasks_planned else 0.0,
        )

        return MvpStatsResponse(
            summary=MvpSummary(
                productivity_score=productivity_score,
                weekly_change=f"{weekly_change:+.0f}%",
            ),
            execution=MvpExecution(
                tasks_completed=tasks_completed,
                tasks_planned=tasks_planned,
                completion_rate=completion_rate,
                plan_completion_rate=completion_rate,
                high_priority_completion_rate=high_priority_completion_rate,
                skip_rate=skip_rate,
                skipped_tasks=skipped_tasks,
                planned_high_priority_tasks=len(high_priority_tasks),
                completed_high_priority_tasks=len(completed_high_priority_tasks),
                planned_minutes=total_planned,
                completed_minutes=completed_minutes,
                overload_status=overload_status,
                overflow_count=overflow_count,
                schedule_stability=schedule_stability,
                total_productive_minutes=total_actual,
                streak=streak,
                spillover_rate=spillover_rate,
            ),
            quality=MvpQuality(
                focus_time=focus_minutes,
                focus_minutes=focus_minutes,
                efficiency_score=efficiency_score,
            ),
            strategy=MvpStrategy(
                high_value_work_ratio=high_value_work_ratio,
                goal_alignment_rate=goal_alignment_rate,
                goal_alignment=goal_alignment,
            ),
            progress=MvpProgress(
                tasks_completed_diff=current_week_completed - last_week_completed,
                focus_time_diff=current_week_focus - last_week_focus,
                efficiency_diff=round(current_week_efficiency - last_week_efficiency, 2),
                this_week_completed=current_week_completed,
                last_week_completed=last_week_completed,
            ),
            insights=insights[:3],
            trend=self._build_weekly_trend(tasks, now),
        )

    def _build_weekly_trend(self, tasks: list[MvpTaskInput], now: datetime) -> list[MvpTrendPoint]:
        points: list[MvpTrendPoint] = []
        for offset in range(6, -1, -1):
            day = (now - timedelta(days=offset)).date()
            planned_tasks = [
                task for task in tasks if self._is_planned_for_today(task, day)
            ]
            daily_tasks = [
                task
                for task in tasks
                if task.completed_at is not None and task.completed_at.date() == day
            ]
            completed = len(daily_tasks)
            planned = max(1, len(planned_tasks))
            daily_focus = sum(
                task.actual_time_spent for task in daily_tasks if task.is_deep_work
            )
            daily_actual = sum(task.actual_time_spent for task in daily_tasks)
            daily_planned = sum(task.duration for task in daily_tasks)
            daily_efficiency = (daily_actual / daily_planned) if daily_planned else 0.0
            planned_high_priority = [
                task for task in planned_tasks if self._is_high_priority(task.priority)
            ]
            completed_high_priority = [
                task for task in daily_tasks if self._is_high_priority(task.priority)
            ]
            daily_score = min(
                ((completed / planned) * 0.45)
                + (min(daily_efficiency, 1.0) * 0.2)
                + (min(daily_focus / 180, 1.0) * 0.15)
                + (
                    self._percentage(
                        len(completed_high_priority),
                        len(planned_high_priority),
                    )
                    / 100
                    * 0.2
                ),
                1.0,
            )
            points.append(MvpTrendPoint(label=day.strftime("%a"), value=round(daily_score, 2)))
        return points

    async def _tasks_from_db(self) -> list[MvpTaskInput]:
        today = datetime.now(timezone.utc).date()
        tasks = await self.task_repository.list_all()
        return [
            MvpTaskInput(
                id=str(task.id),
                title=task.title,
                duration=max(int(task.duration), 1),
                actual_time_spent=self._time_spent(task),
                priority=self._normalize_priority_value(int(task.priority)),
                goal_id=str(task.goal_id) if task.goal_id is not None else "unassigned",
                status=self._normalize_status(getattr(task.status, "value", task.status)),
                created_at=task.created_at,
                updated_at=getattr(task, "updated_at", None),
                completed_at=task.completed_at,
                is_deep_work=int(task.priority) <= 2 or task.energy_level.value == "HIGH",
                scheduled_for_today=any(
                    block.task_id == task.id and block.start_time.date() == today
                    for block in task.time_blocks
                ),
                has_goal=task.goal_id is not None,
                reschedule_count=max(int(task.reschedule_count), 0),
            )
            for task in tasks
        ]

    async def _goals_from_db(self) -> list[MvpGoalInput]:
        goals = await self.goal_repository.list_all()
        return [
            MvpGoalInput(id=str(goal.id), name=goal.name, priority=goal.priority)
            for goal in goals
        ]

    def _time_spent(self, task) -> int:
        tracked = sum(
            session.duration_minutes
            for session in task.pomodoro_sessions
            if not session.is_break
        )
        if tracked > 0:
            return tracked
        if task.completed_at is not None:
            return task.duration
        return 0

    def _normalize_tasks(self, tasks: list[MvpTaskInput]) -> list[MvpTaskInput]:
        return [
            task.model_copy(
                update={
                    "status": self._normalize_status(task.status),
                    "priority": self._normalize_priority_value(task.priority),
                    "has_goal": task.has_goal or task.goal_id != "unassigned",
                    "reschedule_count": max(int(task.reschedule_count), 0),
                }
            )
            for task in tasks
        ]

    def _is_planned_for_today(self, task: MvpTaskInput, target_day: date) -> bool:
        if task.scheduled_for_today:
            return True
        if task.completed_at is not None and task.completed_at.date() == target_day:
            return True
        if task.updated_at is not None and task.updated_at.date() == target_day and task.status == "skipped":
            return True
        return False

    def _build_insights(
        self,
        *,
        tasks_planned: int,
        completion_rate: float,
        high_priority_completion_rate: float,
        skip_rate: float,
        focus_minutes: int,
        total_planned_minutes: int,
        overload_status: str,
        average_duration: float,
    ) -> list[str]:
        insights: list[str] = []
        if tasks_planned == 0:
            return ["No planned tasks today. Add one important task to build momentum."]
        if high_priority_completion_rate >= 75:
            insights.append("You completed most high-priority work today.")
        if skip_rate >= 40:
            insights.append("You skipped several planned tasks. Tomorrow may need a lighter plan.")
        if focus_minutes >= 60:
            insights.append("Good focus consistency today.")
        if overload_status == "high":
            insights.append("Today may have been overloaded.")
        elif overload_status == "medium":
            insights.append("Today carried a fairly heavy plan.")
        if completion_rate < 40:
            insights.append("Today's plan may have been too heavy.")
        if average_duration >= 90 and skip_rate >= 25:
            insights.append("You skipped multiple long tasks. Try smaller blocks tomorrow.")
        if total_planned_minutes <= 90 and completion_rate >= 70:
            insights.append("Your plan was light today. Add one important task if you still have energy.")
        if not insights:
            insights.append("Execution stayed steady today. Keep protecting the next important block.")
        if len(insights) == 1:
            insights.append("Keep tomorrow realistic and protect your first important block.")
        return insights[:5]

    def _build_overload_status(
        self,
        *,
        planned_minutes: int,
        tasks_planned: int,
        skip_rate: float,
        schedule_stability: int,
        overflow_count: int | None,
    ) -> str:
        overflow_events = overflow_count or 0
        if (
            planned_minutes >= 540
            or tasks_planned >= 8
            or overflow_events >= 2
            or skip_rate >= 40
        ):
            return "high"
        if (
            planned_minutes >= 420
            or tasks_planned >= 5
            or schedule_stability >= 3
            or skip_rate >= 20
        ):
            return "medium"
        return "low"

    @staticmethod
    def _normalize_status(status: str) -> str:
        normalized = str(status).lower()
        if normalized == "in_progress":
            return "pending"
        if normalized not in {"pending", "completed", "skipped"}:
            return "pending"
        return normalized

    @staticmethod
    def _normalize_priority_value(priority: int) -> int:
        try:
            value = int(priority)
        except (TypeError, ValueError):
            return 3
        return min(max(value, 1), 5)

    @staticmethod
    def _is_high_priority(priority: int) -> bool:
        return priority <= 2

    @staticmethod
    def _percentage(numerator: int, denominator: int) -> float:
        if denominator <= 0:
            return 0.0
        return round((numerator / denominator) * 100, 2)
