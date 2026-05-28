from __future__ import annotations

from collections import defaultdict
from datetime import date, timedelta

from app.models.enums import TimeBlockKind
from app.models.time_block import TimeBlock
from app.scheduler.models import ScheduledBlock


class TimeBlockManager:
    def to_persisted_blocks(
        self,
        *,
        scheduled_blocks: list[ScheduledBlock],
        locked_blocks: list[TimeBlock],
        preserved_blocks: list[TimeBlock],
    ) -> list[TimeBlock]:
        generated: list[TimeBlock] = []
        for block in sorted(scheduled_blocks, key=lambda item: (item.start_time, str(item.task_id or ""))):
            generated.append(
                TimeBlock(
                    task_id=block.task_id,
                    start_time=block.start_time,
                    end_time=block.end_time,
                    kind=TimeBlockKind.TASK,
                    auto_generated=True,
                    locked=False,
                )
            )
            buffer_minutes = int(block.metadata.get("buffer_minutes", 0))
            if buffer_minutes > 0:
                generated.append(
                    TimeBlock(
                        task_id=None,
                        start_time=block.end_time,
                        end_time=block.end_time + timedelta(minutes=buffer_minutes),
                        kind=TimeBlockKind.BUFFER,
                        auto_generated=True,
                        locked=False,
                    )
                )
        self.validate_no_overlaps(generated + locked_blocks + preserved_blocks)
        return generated

    def validate_no_overlaps(self, blocks: list[TimeBlock]) -> None:
        by_day: dict[date, list[TimeBlock]] = defaultdict(list)
        for block in blocks:
            by_day[block.start_time.date()].append(block)
        for day_blocks in by_day.values():
            ordered = sorted(day_blocks, key=lambda item: (item.start_time, item.end_time))
            for left, right in zip(ordered, ordered[1:]):
                if right.start_time < left.end_time:
                    raise ValueError(
                        f"Overlapping blocks detected: {left.start_time.isoformat()} - {left.end_time.isoformat()} overlaps with "
                        f"{right.start_time.isoformat()} - {right.end_time.isoformat()}"
                    )
