from __future__ import annotations

from datetime import datetime, timedelta, timezone

from app.models.goal import Goal
from app.models.task import Task


class MemoryStore:
    def __init__(self) -> None:
        self.tasks: dict[str, Task] = {}
        self.goals: dict[str, Goal] = {}
        self._seed()

    def reset(self) -> None:
        self.tasks.clear()
        self.goals.clear()
        self._seed()

    def _seed(self) -> None:
        if self.tasks or self.goals:
            return

        now = datetime.now(timezone.utc)
        goal_gmat = Goal(
            id="goal-gmat",
            name="GMAT Prep",
            priority=5,
            created_at=now - timedelta(days=10),
        )
        goal_startup = Goal(
            id="goal-startup",
            name="Startup",
            priority=4,
            created_at=now - timedelta(days=7),
        )
        self.goals = {
            goal_gmat.id: goal_gmat,
            goal_startup.id: goal_startup,
        }

        task_quant = Task(
            id="task-quant",
            title="Quant Revision",
            duration=90,
            actual_time_spent=85,
            priority=5,
            goal_id=goal_gmat.id,
            status="completed",
            scheduled_time=now - timedelta(days=1, hours=2),
            created_at=now - timedelta(days=3),
            completed_at=now - timedelta(days=1, hours=1),
            notification_enabled=True,
            alarm_enabled=True,
        )
        task_founder = Task(
            id="task-founder",
            title="Founder Deep Work",
            duration=120,
            actual_time_spent=0,
            priority=4,
            goal_id=goal_startup.id,
            status="pending",
            scheduled_time=now + timedelta(hours=2),
            created_at=now - timedelta(days=2),
            completed_at=None,
            notification_enabled=True,
            alarm_enabled=False,
        )
        task_review = Task(
            id="task-review",
            title="Weekly Review",
            duration=45,
            actual_time_spent=0,
            priority=3,
            goal_id=goal_startup.id,
            status="pending",
            scheduled_time=None,
            created_at=now - timedelta(days=1, hours=2),
            completed_at=None,
            notification_enabled=False,
            alarm_enabled=False,
        )
        self.tasks = {
            task_quant.id: task_quant,
            task_founder.id: task_founder,
            task_review.id: task_review,
        }


memory_store = MemoryStore()
