from __future__ import annotations

from datetime import datetime, timedelta, timezone

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models.daily_plan import DailyPlan
from app.models.enums import TaskStatus
from app.models.task import Task
from app.models.user import User
from app.schemas.stats import (
    GoalAlignmentItem,
    MvpExecution,
    MvpGoalInput,
    MvpProgress,
    MvpQuality,
    MvpStatsResponse,
    MvpSummary,
    MvpTaskInput,
    MvpStrategy,
    StatsResponse,
    WeeklyTrendPoint,
)


class AnalyticsService:
    def __init__(self, db: Session) -> None:
        self.db = db

    def build_stats(self, user: User) -> StatsResponse:
        total_tasks = self.db.scalar(select(func.count()).select_from(Task).where(Task.user_id == user.id)) or 0
        completed_tasks = (
            self.db.scalar(
                select(func.count()).select_from(Task).where(
                    Task.user_id == user.id,
                    Task.status == TaskStatus.completed,
                )
            )
            or 0
        )

        completion_rate = round((completed_tasks / total_tasks) * 100, 2) if total_tasks else 0.0

        today = datetime.now(timezone.utc).date()
        today_plan = self.db.scalar(
            select(DailyPlan).where(DailyPlan.user_id == user.id, DailyPlan.plan_date == today)
        )
        daily_productivity_score = round(min((today_plan.productive_minutes if today_plan else 0) / 540, 1) * 100, 2)

        weekly_trends: list[WeeklyTrendPoint] = []
        for offset in range(6, -1, -1):
            current_day = today - timedelta(days=offset)
            day_tasks = list(
                self.db.scalars(
                    select(Task).where(
                        Task.user_id == user.id,
                        func.date(Task.updated_at) == current_day,
                    )
                ).all()
            )
            day_total = len(day_tasks)
            day_completed = sum(1 for task in day_tasks if task.status == TaskStatus.completed)
            day_plan = self.db.scalar(
                select(DailyPlan).where(DailyPlan.user_id == user.id, DailyPlan.plan_date == current_day)
            )
            trend_completion = round((day_completed / day_total) * 100, 2) if day_total else 0.0
            trend_productivity = round(min((day_plan.productive_minutes if day_plan else 0) / 540, 1) * 100, 2)
            weekly_trends.append(
                WeeklyTrendPoint(
                    date=current_day.isoformat(),
                    completion_rate=trend_completion,
                    productivity_score=trend_productivity,
                )
            )

        alerts: list[str] = []
        pending_tasks = total_tasks - completed_tasks
        if pending_tasks >= 10:
            alerts.append("Task backlog is growing.")
        if completion_rate < 50 and total_tasks >= 5:
            alerts.append("Completion rate is below target.")

        return StatsResponse(
            completion_rate=completion_rate,
            daily_productivity_score=daily_productivity_score,
            completed_tasks=completed_tasks,
            total_tasks=total_tasks,
            weekly_trends=weekly_trends,
            alerts=alerts,
        )

    @staticmethod
    def build_mvp_stats(tasks: list[MvpTaskInput], goals: list[MvpGoalInput]) -> MvpStatsResponse:
        now = datetime.now(timezone.utc)
        week_start = now - timedelta(days=7)
        previous_week_start = now - timedelta(days=14)

        def actual_minutes(task: MvpTaskInput) -> int:
            return task.actual_time_spent or 0

        tasks_planned = len(tasks)
        tasks_completed = sum(1 for task in tasks if task.status == "completed")
        total_productive_minutes = sum(actual_minutes(task) for task in tasks if task.status == "completed")
        total_planned_minutes = sum(task.duration for task in tasks)
        completion_rate = round((tasks_completed / tasks_planned) * 100, 2) if tasks_planned else 0.0
        spillover_count = sum(1 for task in tasks if task.status != "completed")
        spillover_rate = round((spillover_count / tasks_planned) * 100, 2) if tasks_planned else 0.0

        active_days = {
            completed_at.date()
            for task in tasks
            if task.completed_at is not None and actual_minutes(task) > 0
            for completed_at in [task.completed_at]
        }
        streak = min(len(active_days), 7)

        focus_time = sum(actual_minutes(task) for task in tasks if task.is_deep_work and task.status == "completed")
        efficiency_score = round(total_productive_minutes / total_planned_minutes, 2) if total_planned_minutes else 0.0
        focus_ratio = min(focus_time / 240, 1.0) if focus_time else 0.0
        productivity_score = round(
            min(
                (
                    ((completion_rate / 100) * 0.5)
                    + (min(efficiency_score, 1.0) * 0.25)
                    + (focus_ratio * 0.25)
                )
                * 100,
                100,
            )
        )

        total_time = sum(actual_minutes(task) for task in tasks)
        high_value_time = sum(
            actual_minutes(task) for task in tasks if task.priority >= 4 and task.status == "completed"
        )
        high_value_work_ratio = round((high_value_time / total_time) * 100, 2) if total_time else 0.0

        goal_map = {goal.id: goal for goal in goals}
        goal_alignment: list[GoalAlignmentItem] = []
        for goal in goals:
            goal_time = sum(actual_minutes(task) for task in tasks if task.goal_id == goal.id)
            percent = round((goal_time / total_time) * 100, 2) if total_time else 0.0
            goal_alignment.append(
                GoalAlignmentItem(
                    goal_id=goal.id,
                    goal_name=goal.name,
                    percent=percent,
                )
            )

        this_week_tasks = [task for task in tasks if task.completed_at and task.completed_at >= week_start]
        last_week_tasks = [
            task
            for task in tasks
            if task.completed_at and previous_week_start <= task.completed_at < week_start
        ]
        this_week_completed = len(this_week_tasks)
        last_week_completed = len(last_week_tasks)
        this_week_focus = sum(actual_minutes(task) for task in this_week_tasks if task.is_deep_work)
        last_week_focus = sum(actual_minutes(task) for task in last_week_tasks if task.is_deep_work)
        this_week_planned = sum(task.duration for task in this_week_tasks)
        last_week_planned = sum(task.duration for task in last_week_tasks)
        this_week_efficiency = (
            sum(actual_minutes(task) for task in this_week_tasks) / this_week_planned if this_week_planned else 0.0
        )
        last_week_efficiency = (
            sum(actual_minutes(task) for task in last_week_tasks) / last_week_planned if last_week_planned else 0.0
        )

        weekly_change_value = 0.0
        if last_week_completed > 0:
            weekly_change_value = ((this_week_completed - last_week_completed) / last_week_completed) * 100
        elif this_week_completed > 0:
            weekly_change_value = 100.0
        weekly_change = f"{weekly_change_value:+.0f}%"

        insights: list[str] = []
        if this_week_completed > last_week_completed:
            insights.append("You are improving compared to last week.")
        if high_value_work_ratio < 50 and total_time > 0:
            insights.append("You are spending too much time on low-value work.")
        if focus_time >= 180:
            insights.append("Your focus time is strong.")
        if efficiency_score < 0.75:
            insights.append("Execution is slipping behind plan.")
        if not insights:
            insights.append("Your execution is steady. Keep protecting focus blocks.")
        insights = insights[:3]

        # Keep goal_map referenced for future evolution and avoid silent orphan goal ids.
        _ = goal_map

        return MvpStatsResponse(
            summary=MvpSummary(
                productivity_score=productivity_score,
                weekly_change=weekly_change,
            ),
            execution=MvpExecution(
                tasks_completed=tasks_completed,
                tasks_planned=tasks_planned,
                completion_rate=completion_rate,
                total_productive_minutes=total_productive_minutes,
                streak=streak,
                spillover_rate=spillover_rate,
            ),
            quality=MvpQuality(
                focus_time=focus_time,
                efficiency_score=round(efficiency_score, 2),
            ),
            strategy=MvpStrategy(
                high_value_work_ratio=high_value_work_ratio,
                goal_alignment=goal_alignment,
            ),
            progress=MvpProgress(
                tasks_completed_diff=this_week_completed - last_week_completed,
                focus_time_diff=this_week_focus - last_week_focus,
                efficiency_diff=round(this_week_efficiency - last_week_efficiency, 2),
                this_week_completed=this_week_completed,
                last_week_completed=last_week_completed,
            ),
            insights=insights,
        )
