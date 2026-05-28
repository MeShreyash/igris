from __future__ import annotations

from app.domain.task import Task
from app.domain.timeline import DaySchedule, TimeBlock


class TimelineReconstructor:
    def rebuild_from_source(
        self,
        *,
        schedule: DaySchedule | None,
        tasks: list[Task],
        recovered_blocks: list[TimeBlock],
    ) -> DaySchedule:
        if schedule is not None and schedule.blocks:
            return schedule

        blocks = sorted(recovered_blocks, key=lambda block: block.start_time)
        if schedule is None:
            return DaySchedule(user_id=tasks[0].user_id, date=tasks[0].scheduled_date or "", blocks=blocks, generated_at=tasks[0].updated_at)
        schedule.blocks = blocks
        return schedule
