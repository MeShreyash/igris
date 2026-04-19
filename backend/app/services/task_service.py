from __future__ import annotations

from datetime import datetime, timezone
from uuid import uuid4

from fastapi import HTTPException

from app.models.task import Task
from app.schemas.task import TaskCreate, TaskUpdate
from app.services.notification_service import NotificationService
from app.storage.memory_store import MemoryStore


class TaskService:
    def __init__(self, store: MemoryStore) -> None:
        self.store = store
        self.notification_service = NotificationService()

    def create_task(self, payload: TaskCreate) -> Task:
        self._ensure_goal_exists(payload.goal_id)
        now = datetime.now(timezone.utc)
        completed_at = now if payload.status == "completed" else None
        task = Task(
            id=str(uuid4()),
            title=payload.title,
            duration=payload.duration,
            actual_time_spent=payload.actual_time_spent,
            priority=payload.priority,
            goal_id=payload.goal_id,
            status=payload.status,
            scheduled_time=payload.scheduled_time,
            created_at=now,
            completed_at=completed_at,
            notification_enabled=payload.notification_enabled,
            alarm_enabled=payload.alarm_enabled,
        )
        self.store.tasks[task.id] = task
        self.notification_service.evaluate_task(task)
        return task

    def list_tasks(self) -> list[Task]:
        return sorted(
            self.store.tasks.values(),
            key=lambda task: (
                task.scheduled_time is None,
                task.scheduled_time or datetime.max.replace(tzinfo=timezone.utc),
                -task.priority,
                task.created_at,
            ),
        )

    def get_task(self, task_id: str) -> Task:
        task = self.store.tasks.get(task_id)
        if task is None:
            raise HTTPException(status_code=404, detail="Task not found")
        return task

    def update_task(self, task_id: str, payload: TaskUpdate) -> Task:
        task = self.get_task(task_id)
        if payload.goal_id is not None:
            self._ensure_goal_exists(payload.goal_id)

        next_status = payload.status if payload.status is not None else task.status
        completed_at = task.completed_at
        if next_status == "completed":
            completed_at = task.completed_at or datetime.now(timezone.utc)
        elif next_status != "completed":
            completed_at = None

        scheduled_time = task.scheduled_time
        if "scheduled_time" in payload.model_fields_set:
            scheduled_time = payload.scheduled_time

        updated = Task(
            id=task.id,
            title=payload.title if payload.title is not None else task.title,
            duration=payload.duration if payload.duration is not None else task.duration,
            actual_time_spent=(
                payload.actual_time_spent
                if payload.actual_time_spent is not None
                else task.actual_time_spent
            ),
            priority=payload.priority if payload.priority is not None else task.priority,
            goal_id=payload.goal_id if payload.goal_id is not None else task.goal_id,
            status=next_status,
            scheduled_time=scheduled_time,
            created_at=task.created_at,
            completed_at=completed_at,
            notification_enabled=(
                payload.notification_enabled
                if payload.notification_enabled is not None
                else task.notification_enabled
            ),
            alarm_enabled=payload.alarm_enabled if payload.alarm_enabled is not None else task.alarm_enabled,
        )
        self.store.tasks[task_id] = updated
        self.notification_service.evaluate_task(updated)
        return updated

    def delete_task(self, task_id: str) -> dict[str, str]:
        self.get_task(task_id)
        del self.store.tasks[task_id]
        return {"message": "Task deleted"}

    def complete_task(self, task_id: str) -> Task:
        task = self.get_task(task_id)
        updated = Task(
            id=task.id,
            title=task.title,
            duration=task.duration,
            actual_time_spent=task.actual_time_spent or task.duration,
            priority=task.priority,
            goal_id=task.goal_id,
            status="completed",
            scheduled_time=task.scheduled_time,
            created_at=task.created_at,
            completed_at=datetime.now(timezone.utc),
            notification_enabled=task.notification_enabled,
            alarm_enabled=task.alarm_enabled,
        )
        self.store.tasks[task_id] = updated
        self.notification_service.evaluate_task(updated)
        return updated

    def skip_task(self, task_id: str) -> Task:
        task = self.get_task(task_id)
        updated = Task(
            id=task.id,
            title=task.title,
            duration=task.duration,
            actual_time_spent=task.actual_time_spent,
            priority=task.priority,
            goal_id=task.goal_id,
            status="skipped",
            scheduled_time=task.scheduled_time,
            created_at=task.created_at,
            completed_at=None,
            notification_enabled=task.notification_enabled,
            alarm_enabled=task.alarm_enabled,
        )
        self.store.tasks[task_id] = updated
        self.notification_service.evaluate_task(updated)
        return updated

    def toggle_notification(self, task_id: str) -> Task:
        task = self.get_task(task_id)
        updated = Task(
            id=task.id,
            title=task.title,
            duration=task.duration,
            actual_time_spent=task.actual_time_spent,
            priority=task.priority,
            goal_id=task.goal_id,
            status=task.status,
            scheduled_time=task.scheduled_time,
            created_at=task.created_at,
            completed_at=task.completed_at,
            notification_enabled=not task.notification_enabled,
            alarm_enabled=task.alarm_enabled,
        )
        self.store.tasks[task_id] = updated
        self.notification_service.evaluate_task(updated)
        return updated

    def toggle_alarm(self, task_id: str) -> Task:
        task = self.get_task(task_id)
        updated = Task(
            id=task.id,
            title=task.title,
            duration=task.duration,
            actual_time_spent=task.actual_time_spent,
            priority=task.priority,
            goal_id=task.goal_id,
            status=task.status,
            scheduled_time=task.scheduled_time,
            created_at=task.created_at,
            completed_at=task.completed_at,
            notification_enabled=task.notification_enabled,
            alarm_enabled=not task.alarm_enabled,
        )
        self.store.tasks[task_id] = updated
        self.notification_service.evaluate_task(updated)
        return updated

    def _ensure_goal_exists(self, goal_id: str) -> None:
        if goal_id not in self.store.goals:
            raise HTTPException(status_code=404, detail="Goal not found")
