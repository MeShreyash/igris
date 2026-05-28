from __future__ import annotations

from datetime import datetime, timezone
from uuid import UUID

from fastapi import HTTPException, status

from app.models.enums import TaskStatus
from app.models.pomodoro_session import PomodoroSession
from app.repositories.pomodoro_repository import PomodoroRepository
from app.repositories.task_repository import TaskRepository
from app.schemas.pomodoro import PomodoroSessionRead


class PomodoroService:
    def __init__(
        self,
        task_repository: TaskRepository,
        pomodoro_repository: PomodoroRepository,
    ) -> None:
        self.task_repository = task_repository
        self.pomodoro_repository = pomodoro_repository

    async def start(self, task_id: UUID, *, is_break: bool) -> PomodoroSession:
        task = await self.task_repository.get(task_id)
        if task is None:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Task not found")
        active_global = await self.pomodoro_repository.get_any_active()
        if active_global is not None and active_global.task_id != task_id:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Another pomodoro session is already active",
            )
        active = await self.pomodoro_repository.get_active_for_task(task_id)
        if active is not None:
            raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Active session already exists")

        if not is_break:
            task.status = TaskStatus.IN_PROGRESS
        session = PomodoroSession(
            task_id=task_id,
            start_time=datetime.now(timezone.utc),
            is_break=is_break,
        )
        return await self.pomodoro_repository.create(session)

    async def stop(self, task_id: UUID, *, ended_at: datetime | None = None) -> PomodoroSession:
        session = await self.pomodoro_repository.get_active_for_task(task_id)
        if session is None:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="No active pomodoro session found")
        session.end_time = ended_at or datetime.now(timezone.utc)
        await self.pomodoro_repository.session.flush()
        await self.pomodoro_repository.session.refresh(session)
        return session

    async def list_sessions(self, task_id: UUID) -> list[PomodoroSession]:
        return await self.pomodoro_repository.list_for_task(task_id)

    @staticmethod
    def serialize(session: PomodoroSession) -> PomodoroSessionRead:
        return PomodoroSessionRead(
            id=session.id,
            task_id=session.task_id,
            start_time=session.start_time,
            end_time=session.end_time,
            duration=session.duration_minutes,
            is_break=session.is_break,
        )
