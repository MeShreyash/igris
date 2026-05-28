from __future__ import annotations

import asyncio
import uuid
from datetime import datetime, timedelta, timezone

from sqlalchemy import delete

from app.db.session import AsyncSessionLocal, init_db
from app.engines.scheduling_engine import SchedulingEngine
from app.engines.scoring_engine import ScoringEngine
from app.models import Goal, PomodoroSession, Task, TimeBlock
from app.models.enums import EnergyLevel, TaskPriority, TaskStatus
from app.repositories.task_repository import TaskRepository
from app.repositories.time_block_repository import TimeBlockRepository
from app.services.reschedule_service import RescheduleService
from app.services.timeline_service import TimelineService


SAMPLE_GOAL_IDS = [
    uuid.UUID("11111111-1111-4111-8111-111111111111"),
    uuid.UUID("22222222-2222-4222-8222-222222222222"),
    uuid.UUID("33333333-3333-4333-8333-333333333333"),
    uuid.UUID("44444444-4444-4444-8444-444444444444"),
]

SAMPLE_TASK_IDS = [
    uuid.UUID("aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1"),
    uuid.UUID("aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2"),
    uuid.UUID("aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa3"),
    uuid.UUID("aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa4"),
    uuid.UUID("aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa5"),
    uuid.UUID("aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa6"),
    uuid.UUID("aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa7"),
    uuid.UUID("aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa8"),
    uuid.UUID("aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa9"),
]


async def main() -> None:
    await init_db()
    now = datetime.now(timezone.utc).replace(microsecond=0)

    async with AsyncSessionLocal() as session:
        await session.execute(delete(PomodoroSession).where(PomodoroSession.task_id.in_(SAMPLE_TASK_IDS)))
        await session.execute(delete(TimeBlock).where(TimeBlock.task_id.in_(SAMPLE_TASK_IDS)))
        await session.execute(delete(Task).where(Task.id.in_(SAMPLE_TASK_IDS)))
        await session.execute(delete(Goal).where(Goal.id.in_(SAMPLE_GOAL_IDS)))

        session.add_all(
            [
                Goal(id=SAMPLE_GOAL_IDS[0], name="Sample: Ship Igris MVP", priority=1),
                Goal(id=SAMPLE_GOAL_IDS[1], name="Sample: Improve health routine", priority=2),
                Goal(id=SAMPLE_GOAL_IDS[2], name="Sample: Learn systems design", priority=3),
                Goal(id=SAMPLE_GOAL_IDS[3], name="Sample: Personal admin", priority=4),
            ]
        )

        session.add_all(
            [
                Task(
                    id=SAMPLE_TASK_IDS[0],
                    title="Sample: Draft onboarding flow",
                    duration=90,
                    priority=TaskPriority.VERY_HIGH,
                    deadline=now + timedelta(hours=5),
                    energy_level=EnergyLevel.HIGH,
                    can_split=True,
                    buffer_time=15,
                    goal_id=SAMPLE_GOAL_IDS[0],
                    notes="Create the first-run checklist and empty states.",
                    created_at=now - timedelta(days=4),
                ),
                Task(
                    id=SAMPLE_TASK_IDS[1],
                    title="Sample: Fix calendar sync edge cases",
                    duration=120,
                    priority=TaskPriority.HIGH,
                    deadline=now + timedelta(days=1),
                    energy_level=EnergyLevel.HIGH,
                    can_split=True,
                    buffer_time=20,
                    status=TaskStatus.IN_PROGRESS,
                    goal_id=SAMPLE_GOAL_IDS[0],
                    notes="Focus on duplicate imports and timezone conversion.",
                    reschedule_count=1,
                    created_at=now - timedelta(days=3),
                ),
                Task(
                    id=SAMPLE_TASK_IDS[2],
                    title="Sample: Add reminder notification copy",
                    duration=45,
                    priority=TaskPriority.MEDIUM,
                    deadline=now + timedelta(days=2),
                    energy_level=EnergyLevel.MEDIUM,
                    buffer_time=10,
                    goal_id=SAMPLE_GOAL_IDS[0],
                    notes="Short actionable notifications for upcoming tasks.",
                    created_at=now - timedelta(days=2),
                ),
                Task(
                    id=SAMPLE_TASK_IDS[3],
                    title="Sample: Morning workout",
                    duration=60,
                    priority=TaskPriority.HIGH,
                    deadline=now + timedelta(hours=20),
                    energy_level=EnergyLevel.HIGH,
                    is_fixed=True,
                    buffer_time=10,
                    goal_id=SAMPLE_GOAL_IDS[1],
                    notes="Fixed block to test scheduler behavior.",
                    created_at=now - timedelta(days=1),
                ),
                Task(
                    id=SAMPLE_TASK_IDS[4],
                    title="Sample: Meal prep for the week",
                    duration=75,
                    priority=TaskPriority.LOW,
                    deadline=now + timedelta(days=3),
                    energy_level=EnergyLevel.LOW,
                    can_split=True,
                    buffer_time=15,
                    goal_id=SAMPLE_GOAL_IDS[1],
                    notes="Batch simple high-protein meals.",
                    created_at=now - timedelta(hours=8),
                ),
                Task(
                    id=SAMPLE_TASK_IDS[5],
                    title="Sample: Read chapter on queues",
                    duration=50,
                    priority=TaskPriority.MEDIUM,
                    deadline=now + timedelta(days=2, hours=6),
                    energy_level=EnergyLevel.MEDIUM,
                    buffer_time=10,
                    goal_id=SAMPLE_GOAL_IDS[2],
                    notes="Compare FIFO, priority queues, and delayed jobs.",
                    created_at=now - timedelta(hours=6),
                ),
                Task(
                    id=SAMPLE_TASK_IDS[6],
                    title="Sample: Watch distributed tracing talk",
                    duration=40,
                    priority=TaskPriority.VERY_LOW,
                    deadline=now + timedelta(days=5),
                    energy_level=EnergyLevel.LOW,
                    buffer_time=5,
                    goal_id=SAMPLE_GOAL_IDS[2],
                    notes="Optional learning task with low urgency.",
                    created_at=now - timedelta(hours=5),
                ),
                Task(
                    id=SAMPLE_TASK_IDS[7],
                    title="Sample: Pay credit card bill",
                    duration=20,
                    priority=TaskPriority.VERY_HIGH,
                    deadline=now - timedelta(hours=3),
                    energy_level=EnergyLevel.LOW,
                    buffer_time=5,
                    goal_id=SAMPLE_GOAL_IDS[3],
                    notes="Overdue task to test urgency states.",
                    reschedule_count=2,
                    created_at=now - timedelta(days=5),
                ),
                Task(
                    id=SAMPLE_TASK_IDS[8],
                    title="Sample: Submit weekly review",
                    duration=35,
                    priority=TaskPriority.MEDIUM,
                    deadline=now - timedelta(days=1),
                    energy_level=EnergyLevel.MEDIUM,
                    buffer_time=5,
                    status=TaskStatus.COMPLETED,
                    goal_id=SAMPLE_GOAL_IDS[3],
                    notes="Completed sample with a pomodoro history.",
                    completed_at=now - timedelta(hours=10),
                    created_at=now - timedelta(days=2),
                ),
            ]
        )

        session.add_all(
            [
                PomodoroSession(
                    id=uuid.UUID("bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1"),
                    task_id=SAMPLE_TASK_IDS[1],
                    start_time=now - timedelta(hours=2),
                    end_time=now - timedelta(minutes=95),
                    is_break=False,
                ),
                PomodoroSession(
                    id=uuid.UUID("bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2"),
                    task_id=SAMPLE_TASK_IDS[1],
                    start_time=now - timedelta(minutes=90),
                    end_time=now - timedelta(minutes=80),
                    is_break=True,
                ),
                PomodoroSession(
                    id=uuid.UUID("bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb3"),
                    task_id=SAMPLE_TASK_IDS[8],
                    start_time=now - timedelta(hours=12),
                    end_time=now - timedelta(hours=11, minutes=25),
                    is_break=False,
                ),
            ]
        )

        await session.flush()
        reschedule_service = RescheduleService(
            task_repository=TaskRepository(session),
            time_block_repository=TimeBlockRepository(session),
            scheduling_engine=SchedulingEngine(ScoringEngine()),
            timeline_service=TimelineService(TimeBlockRepository(session)),
        )
        await reschedule_service.reschedule(horizon_days=5)
        await session.commit()

    print("Seeded sample goals, tasks, pomodoro sessions, and timeline blocks.")


if __name__ == "__main__":
    asyncio.run(main())
