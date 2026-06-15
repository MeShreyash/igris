from __future__ import annotations

from fastapi import HTTPException, status

from app.models.goal import Goal
from app.repositories.goal_repository import GoalRepository
from app.repositories.task_repository import TaskRepository
from app.schemas.goal import GoalCreate, GoalUpdate


class GoalService:
    def __init__(
        self,
        goal_repository: GoalRepository,
        task_repository: TaskRepository,
    ) -> None:
        self.goal_repository = goal_repository
        self.task_repository = task_repository

    async def create_goal(self, payload: GoalCreate) -> Goal:
        goal = Goal(
            user_id=self.goal_repository.user_id,
            name=payload.name,
            priority=payload.priority,
        )
        return await self.goal_repository.create(goal)

    async def list_goals(self) -> list[Goal]:
        return await self.goal_repository.list_all()

    async def get_goal(self, goal_id) -> Goal:
        goal = await self.goal_repository.get(goal_id)
        if goal is None:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Goal not found")
        return goal

    async def update_goal(self, goal_id, payload: GoalUpdate) -> Goal:
        goal = await self.get_goal(goal_id)
        for field, value in payload.model_dump(exclude_unset=True).items():
            setattr(goal, field, value)
        await self.goal_repository.session.flush()
        await self.goal_repository.session.refresh(goal)
        return goal

    async def delete_goal(self, goal_id) -> dict[str, str]:
        goal = await self.get_goal(goal_id)
        if await self.task_repository.count_goal_tasks(goal.id) > 0:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Goal cannot be deleted while tasks are linked to it",
            )
        await self.goal_repository.delete(goal)
        return {"message": "Goal deleted"}
