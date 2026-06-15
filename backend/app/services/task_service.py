from __future__ import annotations

from datetime import datetime, timezone
from uuid import UUID

from fastapi import HTTPException, status

from app.core.logging import get_logger
from app.engines.progress_engine import ProgressEngine
from app.engines.scoring_engine import ScoringEngine
from app.models.enums import TaskStatus
from app.models.task import Task
from app.repositories.goal_repository import GoalRepository
from app.repositories.pomodoro_repository import PomodoroRepository
from app.repositories.task_repository import TaskRepository
from app.schemas.task import TaskAnalytics, TaskCreate, TaskOrderPatch, TaskRead, TaskUpdate

logger = get_logger(__name__)


class TaskService:
    def __init__(
        self,
        task_repository: TaskRepository,
        goal_repository: GoalRepository,
        pomodoro_repository: PomodoroRepository,
        scoring_engine: ScoringEngine,
        progress_engine: ProgressEngine,
    ) -> None:
        self.task_repository = task_repository
        self.goal_repository = goal_repository
        self.pomodoro_repository = pomodoro_repository
        self.scoring_engine = scoring_engine
        self.progress_engine = progress_engine

    async def create_task(self, payload: TaskCreate) -> Task:
        await self._ensure_goal_exists(payload.goal_id)
        task = Task(user_id=self.task_repository.user_id, **payload.model_dump())
        if task.queue_order is None:
            task.queue_order = await self.task_repository.max_queue_order() + 1
        if task.status == TaskStatus.COMPLETED:
            task.completed_at = datetime.now(timezone.utc)
        created = await self.task_repository.create(task)
        logger.info(
            "task_created",
            extra={
                "context": {
                    "task_id": str(created.id),
                    "goal_id": str(created.goal_id) if created.goal_id else None,
                    "today_order": created.today_order,
                    "queue_order": created.queue_order,
                }
            },
        )
        return created

    async def list_tasks(self) -> list[Task]:
        return await self.task_repository.list_all()

    async def get_task(self, task_id: UUID) -> Task:
        task = await self.task_repository.get(task_id)
        if task is None:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Task not found")
        return task

    async def update_task(self, task_id: UUID, payload: TaskUpdate) -> Task:
        task = await self.get_task(task_id)
        previous_status = task.status
        previous_today_order = task.today_order
        previous_queue_order = task.queue_order
        updates = payload.model_dump(exclude_unset=True)
        if "goal_id" in updates:
            await self._ensure_goal_exists(updates["goal_id"])
        for field, value in updates.items():
            setattr(task, field, value)
        if task.status == TaskStatus.COMPLETED:
            task.completed_at = task.completed_at or datetime.now(timezone.utc)
            task.today_order = None
        elif task.status == TaskStatus.SKIPPED:
            task.today_order = None
        else:
            task.completed_at = None
        if task.today_order is not None:
            task.queue_order = None
        elif task.queue_order is None and task.status not in {TaskStatus.COMPLETED, TaskStatus.SKIPPED}:
            task.queue_order = await self.task_repository.max_queue_order() + 1
        if task.status in {TaskStatus.COMPLETED, TaskStatus.SKIPPED}:
            active_session = await self.pomodoro_repository.get_active_for_task(task_id)
            if active_session is not None:
                active_session.end_time = datetime.now(timezone.utc)
        await self.task_repository.session.flush()
        await self.task_repository.session.refresh(task)
        logger.info(
            "task_updated",
            extra={
                "context": {
                    "task_id": str(task.id),
                    "status_from": previous_status.value,
                    "status_to": task.status.value,
                    "today_order_from": previous_today_order,
                    "today_order_to": task.today_order,
                    "queue_order_from": previous_queue_order,
                    "queue_order_to": task.queue_order,
                    "queue_to_today": previous_today_order is None and task.today_order is not None,
                    "today_to_queue": previous_today_order is not None and task.today_order is None,
                }
            },
        )
        return task

    async def delete_task(self, task_id: UUID) -> dict[str, str]:
        task = await self.get_task(task_id)
        await self.task_repository.delete(task)
        logger.info(
            "task_deleted",
            extra={"context": {"task_id": str(task.id)}},
        )
        return {"message": "Task deleted"}

    async def reorder_tasks(self, items: list[TaskOrderPatch]) -> list[Task]:
        ordered: list[Task] = []
        for item in items:
            task = await self.get_task(item.id)
            task.today_order = item.today_order
            task.queue_order = item.queue_order
            if item.today_order is not None:
                task.status = TaskStatus.PENDING if task.status == TaskStatus.SKIPPED else task.status
            ordered.append(task)
        await self.task_repository.session.flush()
        for task in ordered:
            await self.task_repository.session.refresh(task)
        logger.info(
            "task_reordered",
            extra={
                "context": {
                    "count": len(ordered),
                    "task_ids": [str(task.id) for task in ordered],
                }
            },
        )
        return ordered

    async def serialize_task(self, task: Task) -> TaskRead:
        metrics = self._build_metrics(task)
        return TaskRead(
            id=task.id,
            title=task.title,
            duration=task.duration,
            priority=task.priority,
            deadline=task.deadline,
            created_at=task.created_at,
            updated_at=task.updated_at,
            energy_level=task.energy_level,
            is_fixed=task.is_fixed,
            can_split=task.can_split,
            buffer_time=task.buffer_time,
            status=task.status,
            goal_id=task.goal_id,
            notes=task.notes,
            alarm_enabled=task.alarm_enabled,
            completed_at=task.completed_at,
            reschedule_count=task.reschedule_count,
            today_order=task.today_order,
            queue_order=task.queue_order,
            **metrics,
        )

    async def build_analytics(self, task_id: UUID) -> TaskAnalytics:
        task = await self.get_task(task_id)
        time_spent = self._time_spent(task)
        overdue = task.deadline is not None and task.deadline < datetime.now(timezone.utc)
        completion_rate = min((time_spent / max(task.duration, 1)) * 100.0, 100.0)
        extra = max(time_spent - task.duration, 0)
        buffer_usage_percent = (
            min((extra / max(task.buffer_time, 1)) * 100.0, 100.0) if task.buffer_time > 0 else 0.0
        )
        return TaskAnalytics(
            task_id=task.id,
            planned_duration=task.duration,
            actual_time_spent=time_spent,
            completion_rate=round(completion_rate, 2),
            overdue=overdue,
            buffer_usage_percent=round(buffer_usage_percent, 2),
            delay_frequency=task.reschedule_count,
        )

    def _build_metrics(self, task: Task) -> dict:
        time_spent = self._time_spent(task)
        score = self.scoring_engine.score_task(task)
        progress = self.progress_engine.evaluate(task, time_spent)
        return {
            "score": score.score,
            "urgency_score": score.urgency_score,
            "deadline_score": score.deadline_score,
            "time_spent": time_spent,
            "progress_state": progress.state,
            "buffer_mode": progress.buffer_mode,
            "overflow": progress.overflow,
        }

    def _time_spent(self, task: Task) -> int:
        return sum(session.duration_minutes for session in task.pomodoro_sessions if not session.is_break)

    async def _ensure_goal_exists(self, goal_id: UUID | None) -> None:
        if goal_id is None:
            return
        if await self.goal_repository.get(goal_id) is None:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Goal not found")
