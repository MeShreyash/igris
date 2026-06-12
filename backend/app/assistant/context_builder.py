from __future__ import annotations

from datetime import datetime, timezone

from app.assistant.models import AssistantContext
from app.schemas.stats import MvpStatsRequest
from app.services.goal_service import GoalService
from app.services.stats_service import StatsService
from app.services.task_service import TaskService
from app.services.timeline_service import TimelineService


class AssistantContextBuilder:
    def __init__(
        self,
        *,
        task_service: TaskService,
        goal_service: GoalService,
        timeline_service: TimelineService,
        stats_service: StatsService,
    ) -> None:
        self.task_service = task_service
        self.goal_service = goal_service
        self.timeline_service = timeline_service
        self.stats_service = stats_service

    async def build(self) -> AssistantContext:
        tasks = await self.task_service.list_tasks()
        goals = await self.goal_service.list_goals()
        timeline = await self.timeline_service.get_day_schedule(datetime.now(timezone.utc).date())
        stats = await self.stats_service.build_mvp_stats(MvpStatsRequest())
        today_ids = {block.task_id for block in timeline.blocks if block.task_id is not None}
        active = next(
            (
                session
                for task in tasks
                for session in task.pomodoro_sessions
                if session.end_time is None and not session.is_break
            ),
            None,
        )
        return AssistantContext(
            today_tasks=[
                self._task_summary(task)
                for task in tasks
                if task.id in today_ids and task.status.name not in {"COMPLETED", "SKIPPED"}
            ],
            queue_tasks=[
                self._task_summary(task)
                for task in tasks
                if task.id not in today_ids and task.status.name not in {"COMPLETED", "SKIPPED"}
            ],
            goals=[
                {"id": str(goal.id), "name": goal.name, "priority": goal.priority}
                for goal in goals
            ],
            stats_summary={
                "completion_rate": stats.execution.plan_completion_rate,
                "skip_rate": stats.execution.skip_rate,
                "focus_minutes": stats.quality.focus_minutes,
                "overload_status": stats.execution.overload_status,
                "insights": stats.insights,
            },
            active_timer=(
                {
                    "task_id": str(active.task_id),
                    "started_at": active.start_time.isoformat(),
                }
                if active is not None
                else None
            ),
        )

    @staticmethod
    def _task_summary(task) -> dict[str, object]:
        return {
            "id": str(task.id),
            "title": task.title,
            "duration": task.duration,
            "priority": int(task.priority),
            "status": task.status.value,
            "goal_id": str(task.goal_id) if task.goal_id else None,
        }
