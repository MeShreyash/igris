from __future__ import annotations

from collections import defaultdict
from datetime import datetime, timedelta, timezone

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
        tasks = payload.tasks or await self._tasks_from_db()
        goals = payload.goals or await self._goals_from_db()

        tasks_planned = len(tasks)
        tasks_completed = sum(1 for task in tasks if task.status == "completed")
        total_actual = sum(task.actual_time_spent for task in tasks if task.status == "completed")
        total_planned = sum(task.duration for task in tasks)
        completion_rate = round((tasks_completed / tasks_planned) * 100, 2) if tasks_planned else 0.0
        spillover_rate = round(((tasks_planned - tasks_completed) / tasks_planned) * 100, 2) if tasks_planned else 0.0

        active_days = {
            task.completed_at.date()
            for task in tasks
            if task.completed_at is not None and task.status == "completed"
        }
        streak = min(len(active_days), 7)

        focus_time = sum(
            task.actual_time_spent
            for task in tasks
            if task.status == "completed" and task.is_deep_work
        )
        efficiency_score = round((total_actual / total_planned), 2) if total_planned else 0.0
        focus_score = min((focus_time / 240) * 100, 100) if focus_time else 0.0
        productivity_score = round(
            min(
                (completion_rate * 0.5)
                + (min(efficiency_score, 1.0) * 100 * 0.3)
                + (focus_score * 0.2),
                100,
            )
        )

        total_time = sum(task.actual_time_spent for task in tasks if task.actual_time_spent > 0)
        high_value_time = sum(
            task.actual_time_spent
            for task in tasks
            if task.priority <= 2 and task.actual_time_spent > 0
        )
        high_value_work_ratio = round((high_value_time / total_time) * 100, 2) if total_time else 0.0

        time_by_goal: dict[str, int] = defaultdict(int)
        for task in tasks:
            time_by_goal[task.goal_id] += task.actual_time_spent

        goal_alignment = [
            GoalAlignmentItem(
                goal_id=goal.id,
                goal_name=goal.name,
                percent=round((time_by_goal[goal.id] / total_time) * 100, 2) if total_time else 0.0,
            )
            for goal in goals
        ]

        now = datetime.now(timezone.utc)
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
        current_week_focus = sum(task.actual_time_spent for task in current_week_tasks if task.is_deep_work)
        last_week_focus = sum(task.actual_time_spent for task in last_week_tasks if task.is_deep_work)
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

        insights: list[str] = []
        if current_week_completed > last_week_completed:
            insights.append("You are improving compared to last week")
        if high_value_work_ratio < 50 and total_time > 0:
            insights.append("Too much effort is landing on lower-value work")
        if focus_time >= 180:
            insights.append("Your deep-focus time is strong")
        if not insights:
            insights.append("Execution is steady. Keep going")

        return MvpStatsResponse(
            summary=MvpSummary(
                productivity_score=productivity_score,
                weekly_change=f"{weekly_change:+.0f}%",
            ),
            execution=MvpExecution(
                tasks_completed=tasks_completed,
                tasks_planned=tasks_planned,
                completion_rate=completion_rate,
                total_productive_minutes=total_actual,
                streak=streak,
                spillover_rate=spillover_rate,
            ),
            quality=MvpQuality(
                focus_time=focus_time,
                efficiency_score=efficiency_score,
            ),
            strategy=MvpStrategy(
                high_value_work_ratio=high_value_work_ratio,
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
            daily_tasks = [
                task
                for task in tasks
                if task.completed_at is not None and task.completed_at.date() == day
            ]
            completed = len(daily_tasks)
            planned = max(
                1,
                len([task for task in tasks if task.created_at.date() <= day]),
            )
            daily_focus = sum(
                task.actual_time_spent for task in daily_tasks if task.is_deep_work
            )
            daily_actual = sum(task.actual_time_spent for task in daily_tasks)
            daily_planned = sum(task.duration for task in daily_tasks)
            daily_efficiency = (daily_actual / daily_planned) if daily_planned else 0.0
            daily_score = min(
                ((completed / planned) * 0.5)
                + (min(daily_efficiency, 1.0) * 0.3)
                + (min(daily_focus / 240, 1.0) * 0.2),
                1.0,
            )
            points.append(MvpTrendPoint(label=day.strftime("%a"), value=round(daily_score, 2)))
        return points

    async def _tasks_from_db(self) -> list[MvpTaskInput]:
        tasks = await self.task_repository.list_all()
        return [
            MvpTaskInput(
                id=str(task.id),
                title=task.title,
                duration=task.duration,
                actual_time_spent=self._time_spent(task),
                priority=int(task.priority),
                goal_id=str(task.goal_id) if task.goal_id is not None else "unassigned",
                status=task.status.value.lower(),
                created_at=task.created_at,
                completed_at=task.completed_at,
                is_deep_work=int(task.priority) <= 2 or task.energy_level.value == "HIGH",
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
        tracked = sum(session.duration_minutes for session in task.pomodoro_sessions if not session.is_break)
        if tracked > 0:
            return tracked
        if task.completed_at is not None:
            return task.duration
        return 0
