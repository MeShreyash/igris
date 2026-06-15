from __future__ import annotations

from datetime import datetime, timezone
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.domain.goal import Goal as RedisGoal
from app.models.goal import Goal
from app.redis.client import RedisManager
from app.redis.keys import RedisKeys


class RedisGoalRepository:
    def __init__(self, redis_manager: RedisManager, keys: RedisKeys) -> None:
        self.redis = redis_manager.client
        self.keys = keys

    async def create(self, goal: RedisGoal) -> RedisGoal:
        async with self.redis.pipeline(transaction=True) as pipe:
            await pipe.hset(self.keys.goal(goal.id), mapping=goal.model_dump(mode="json"))
            await pipe.sadd(self.keys.user_goals(goal.user_id), str(goal.id))
            await pipe.execute()
        return goal

    async def get(self, goal_id: UUID) -> RedisGoal | None:
        payload = await self.redis.hgetall(self.keys.goal(goal_id))
        if not payload:
            return None
        return RedisGoal.model_validate(payload)

    async def update(self, goal: RedisGoal) -> RedisGoal:
        goal.updated_at = datetime.now(timezone.utc)
        await self.redis.hset(self.keys.goal(goal.id), mapping=goal.model_dump(mode="json"))
        return goal

    async def delete(self, user_id: UUID, goal_id: UUID) -> None:
        async with self.redis.pipeline(transaction=True) as pipe:
            await pipe.delete(self.keys.goal(goal_id))
            await pipe.srem(self.keys.user_goals(user_id), str(goal_id))
            await pipe.execute()

    async def list_for_user(self, user_id: UUID) -> list[RedisGoal]:
        goal_ids = await self.redis.smembers(self.keys.user_goals(user_id))
        if not goal_ids:
            return []
        async with self.redis.pipeline(transaction=False) as pipe:
            for goal_id in goal_ids:
                await pipe.hgetall(self.keys.goal(goal_id))
            raw_goals = await pipe.execute()
        goals = [RedisGoal.model_validate(item) for item in raw_goals if item]
        return sorted(goals, key=lambda item: (item.priority, item.created_at))


class SqlAlchemyGoalRepository:
    def __init__(self, session: AsyncSession, user_id: UUID) -> None:
        self.session = session
        self.user_id = user_id

    async def create(self, goal: Goal) -> Goal:
        goal.user_id = self.user_id
        self.session.add(goal)
        await self.session.flush()
        await self.session.refresh(goal)
        return goal

    async def get(self, goal_id: UUID) -> Goal | None:
        result = await self.session.execute(
            select(Goal).where(Goal.id == goal_id, Goal.user_id == self.user_id)
        )
        return result.scalars().first()

    async def list_all(self) -> list[Goal]:
        result = await self.session.execute(
            select(Goal)
            .where(Goal.user_id == self.user_id)
            .order_by(Goal.priority.asc(), Goal.created_at.asc())
        )
        return list(result.scalars())

    async def delete(self, goal: Goal) -> None:
        await self.session.delete(goal)


GoalRepository = SqlAlchemyGoalRepository
