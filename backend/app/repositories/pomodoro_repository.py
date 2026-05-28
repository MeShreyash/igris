from __future__ import annotations

from uuid import UUID

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.pomodoro_session import PomodoroSession


class PomodoroRepository:
    def __init__(self, session: AsyncSession) -> None:
        self.session = session

    async def create(self, item: PomodoroSession) -> PomodoroSession:
        self.session.add(item)
        await self.session.flush()
        await self.session.refresh(item)
        return item

    async def get_active_for_task(self, task_id: UUID) -> PomodoroSession | None:
        result = await self.session.execute(
            select(PomodoroSession)
            .where(
                PomodoroSession.task_id == task_id,
                PomodoroSession.end_time.is_(None),
            )
            .order_by(PomodoroSession.start_time.desc())
        )
        return result.scalars().first()

    async def get_any_active(self) -> PomodoroSession | None:
        result = await self.session.execute(
            select(PomodoroSession)
            .where(PomodoroSession.end_time.is_(None))
            .order_by(PomodoroSession.start_time.desc())
        )
        return result.scalars().first()

    async def list_for_task(self, task_id: UUID) -> list[PomodoroSession]:
        result = await self.session.execute(
            select(PomodoroSession)
            .where(PomodoroSession.task_id == task_id)
            .order_by(PomodoroSession.start_time.asc())
        )
        return list(result.scalars())
