from __future__ import annotations

from app.domain.goal import Goal
from app.repositories.goal_repository import RedisGoalRepository


class RedisGoalService:
    def __init__(self, goal_repository: RedisGoalRepository) -> None:
        self.goal_repository = goal_repository

    async def create_goal(self, goal: Goal) -> Goal:
        return await self.goal_repository.create(goal)

    async def list_goals(self, user_id) -> list[Goal]:
        return await self.goal_repository.list_for_user(user_id)
