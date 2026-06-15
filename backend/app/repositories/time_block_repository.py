from __future__ import annotations

from datetime import date, datetime
from uuid import UUID

from sqlalchemy import delete, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.enums import TimeBlockKind
from app.models.time_block import TimeBlock


class TimeBlockRepository:
    def __init__(self, session: AsyncSession, user_id: UUID) -> None:
        self.session = session
        self.user_id = user_id

    async def create_many(self, blocks: list[TimeBlock]) -> list[TimeBlock]:
        for block in blocks:
            block.user_id = self.user_id
        self.session.add_all(blocks)
        await self.session.flush()
        return blocks

    async def list_for_date(self, target_date: date) -> list[TimeBlock]:
        result = await self.session.execute(
            select(TimeBlock)
            .where(
                func.date(TimeBlock.start_time) == target_date,
                TimeBlock.user_id == self.user_id,
            )
            .order_by(TimeBlock.start_time.asc())
        )
        return list(result.scalars())

    async def delete_auto_generated_for_dates(
        self,
        dates: list[date],
        *,
        preserve_ids: list[UUID] | None = None,
    ) -> None:
        if not dates:
            return
        statement = delete(TimeBlock).where(
            func.date(TimeBlock.start_time).in_(dates),
            TimeBlock.auto_generated.is_(True),
            TimeBlock.locked.is_(False),
            TimeBlock.user_id == self.user_id,
        )
        if preserve_ids:
            statement = statement.where(TimeBlock.id.notin_(preserve_ids))
        await self.session.execute(statement)

    async def list_locked_for_dates(self, dates: list[date]) -> list[TimeBlock]:
        if not dates:
            return []
        result = await self.session.execute(
            select(TimeBlock)
            .where(
                func.date(TimeBlock.start_time).in_(dates),
                TimeBlock.locked.is_(True),
                TimeBlock.user_id == self.user_id,
            )
            .order_by(TimeBlock.start_time.asc())
        )
        return list(result.scalars())

    async def reassign_task_blocks(self, task_id: UUID) -> list[TimeBlock]:
        result = await self.session.execute(
            select(TimeBlock)
            .where(TimeBlock.task_id == task_id, TimeBlock.user_id == self.user_id)
            .order_by(TimeBlock.start_time.asc())
        )
        return list(result.scalars())

    async def create_buffer_block(self, start_time: datetime, end_time: datetime) -> TimeBlock:
        block = TimeBlock(
            user_id=self.user_id,
            task_id=None,
            start_time=start_time,
            end_time=end_time,
            kind=TimeBlockKind.BUFFER,
            auto_generated=True,
            locked=False,
        )
        self.session.add(block)
        await self.session.flush()
        return block
