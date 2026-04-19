from __future__ import annotations

from datetime import datetime, timezone
from uuid import uuid4

from fastapi import HTTPException

from app.models.goal import Goal
from app.schemas.goal import GoalCreate, GoalUpdate
from app.storage.memory_store import MemoryStore


class GoalService:
    def __init__(self, store: MemoryStore) -> None:
        self.store = store

    def create_goal(self, payload: GoalCreate) -> Goal:
        goal = Goal(
            id=str(uuid4()),
            name=payload.name,
            priority=payload.priority,
            created_at=datetime.now(timezone.utc),
        )
        self.store.goals[goal.id] = goal
        return goal

    def list_goals(self) -> list[Goal]:
        return sorted(
            self.store.goals.values(),
            key=lambda goal: (-goal.priority, goal.created_at),
        )

    def get_goal(self, goal_id: str) -> Goal:
        goal = self.store.goals.get(goal_id)
        if goal is None:
            raise HTTPException(status_code=404, detail="Goal not found")
        return goal

    def update_goal(self, goal_id: str, payload: GoalUpdate) -> Goal:
        goal = self.get_goal(goal_id)
        updated = Goal(
            id=goal.id,
            name=payload.name if payload.name is not None else goal.name,
            priority=payload.priority if payload.priority is not None else goal.priority,
            created_at=goal.created_at,
        )
        self.store.goals[goal_id] = updated
        return updated

    def delete_goal(self, goal_id: str) -> dict[str, str]:
        self.get_goal(goal_id)
        if any(task.goal_id == goal_id for task in self.store.tasks.values()):
            raise HTTPException(
                status_code=400,
                detail="Goal cannot be deleted while tasks are linked to it",
            )
        del self.store.goals[goal_id]
        return {"message": "Goal deleted"}
