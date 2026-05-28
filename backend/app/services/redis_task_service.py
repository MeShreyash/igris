from __future__ import annotations

from datetime import datetime, timezone
from uuid import UUID

from app.core.config import settings
from app.domain.events import RescheduleEvent
from app.domain.task import Task, TaskStatus
from app.repositories.goal_repository import RedisGoalRepository
from app.repositories.queue_repository import RedisQueueRepository
from app.repositories.task_repository import RedisTaskRepository
from app.scheduler.progress_engine import ProgressStateEngine
from app.scheduler.scoring_engine import TaskScoringEngine


class RedisTaskService:
    def __init__(
        self,
        task_repository: RedisTaskRepository,
        goal_repository: RedisGoalRepository,
        queue_repository: RedisQueueRepository,
        scoring_engine: TaskScoringEngine,
        progress_engine: ProgressStateEngine,
    ) -> None:
        self.task_repository = task_repository
        self.goal_repository = goal_repository
        self.queue_repository = queue_repository
        self.scoring_engine = scoring_engine
        self.progress_engine = progress_engine

    async def create_task(self, task: Task) -> Task:
        if task.goal_id is not None:
            goal = await self.goal_repository.get(task.goal_id)
            if goal is None:
                raise ValueError("Goal does not exist")
        created = await self.task_repository.create(task)
        await self._emit_reschedule(task.user_id, task.id, "task_created")
        return created

    async def list_tasks(self, user_id: UUID) -> list[dict]:
        tasks = await self.task_repository.list_for_user(user_id)
        return [self._enrich(task) for task in tasks]

    async def update_task(self, task: Task) -> Task:
        updated = await self.task_repository.update(task)
        await self._emit_reschedule(task.user_id, task.id, "task_updated")
        return updated

    async def delete_task(self, user_id: UUID, task_id: UUID) -> None:
        await self.task_repository.delete(user_id, task_id)
        await self._emit_reschedule(user_id, task_id, "task_deleted")

    def _enrich(self, task: Task) -> dict:
        score = self.scoring_engine.score(task)
        progress = self.progress_engine.compute(task)
        return {
            "task": task,
            "score": score.score,
            "urgency_score": score.urgency_score,
            "deadline_score": score.deadline_score,
            "time_spent": task.time_spent,
            "progress_state": progress.state,
            "buffer_mode": progress.buffer_mode,
            "overflow": progress.overflow,
        }

    async def _emit_reschedule(self, user_id: UUID, task_id: UUID, reason: str) -> None:
        await self.queue_repository.publish(
            settings.reschedule_stream,
            RescheduleEvent(
                event_type="reschedule.requested",
                user_id=user_id,
                created_at=datetime.now(timezone.utc),
                payload={"task_id": str(task_id)},
                reason=reason,
            ),
        )
