from __future__ import annotations

from datetime import date

from app.repositories.time_block_repository import TimeBlockRepository
from app.schemas.timeline import DayScheduleRead, TimeBlockRead


class TimelineService:
    def __init__(self, time_block_repository: TimeBlockRepository) -> None:
        self.time_block_repository = time_block_repository

    async def get_day_schedule(self, target_date: date) -> DayScheduleRead:
        blocks = await self.time_block_repository.list_for_date(target_date)
        return DayScheduleRead(
            date=target_date,
            blocks=[
                TimeBlockRead(
                    id=block.id,
                    task_id=block.task_id,
                    start_time=block.start_time,
                    end_time=block.end_time,
                    kind=block.kind,
                    auto_generated=block.auto_generated,
                    locked=block.locked,
                )
                for block in blocks
            ],
        )
