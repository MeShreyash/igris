from __future__ import annotations

from datetime import datetime, timezone
from uuid import UUID

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.domain.task import Task as RedisTask
from app.domain.task import TaskStatus as RedisTaskStatus
from app.models.task import Task
from app.redis.client import RedisManager
from app.redis.keys import RedisKeys


class RedisTaskRepository:
    def __init__(self, redis_manager: RedisManager, keys: RedisKeys) -> None:
        self.redis = redis_manager.client
        self.keys = keys

    async def create(self, task: RedisTask) -> RedisTask:
        payload = task.model_dump(mode="json")
        async with self.redis.pipeline(transaction=True) as pipe:
            await pipe.hset(self.keys.task(task.id), mapping=payload)
            await pipe.sadd(self.keys.user_tasks(task.user_id), str(task.id))
            await pipe.zadd(self.keys.task_stack(task.user_id), {str(task.id): task.stack_rank})
            await pipe.execute()
        return task

    async def get(self, task_id: UUID) -> RedisTask | None:
        payload = await self.redis.hgetall(self.keys.task(task_id))
        if not payload:
            return None
        return RedisTask.model_validate(payload)

    async def update(self, task: RedisTask) -> RedisTask:
        task.updated_at = datetime.now(timezone.utc)
        payload = task.model_dump(mode="json")
        async with self.redis.pipeline(transaction=True) as pipe:
            await pipe.hset(self.keys.task(task.id), mapping=payload)
            if task.status == RedisTaskStatus.COMPLETED:
                await pipe.zrem(self.keys.task_stack(task.user_id), str(task.id))
            else:
                await pipe.zadd(self.keys.task_stack(task.user_id), {str(task.id): task.stack_rank})
            await pipe.execute()
        return task

    async def delete(self, user_id: UUID, task_id: UUID) -> None:
        async with self.redis.pipeline(transaction=True) as pipe:
            await pipe.delete(self.keys.task(task_id))
            await pipe.srem(self.keys.user_tasks(user_id), str(task_id))
            await pipe.zrem(self.keys.task_stack(user_id), str(task_id))
            await pipe.execute()

    async def list_for_user(self, user_id: UUID) -> list[RedisTask]:
        task_ids = await self.redis.smembers(self.keys.user_tasks(user_id))
        if not task_ids:
            return []
        async with self.redis.pipeline(transaction=False) as pipe:
            for task_id in task_ids:
                await pipe.hgetall(self.keys.task(task_id))
            raw_tasks = await pipe.execute()
        tasks = [RedisTask.model_validate(item) for item in raw_tasks if item]
        return sorted(tasks, key=lambda item: (item.scheduled_date or "", item.stack_rank, item.created_at))


class SqlAlchemyTaskRepository:
    def __init__(self, session: AsyncSession, user_id: UUID) -> None:
        self.session = session
        self.user_id = user_id

    async def create(self, task: Task) -> Task:
        task.user_id = self.user_id
        self.session.add(task)
        await self.session.flush()
        await self.session.refresh(task, attribute_names=["goal", "pomodoro_sessions", "time_blocks"])
        return task

    async def get(self, task_id: UUID) -> Task | None:
        result = await self.session.execute(
            select(Task)
            .options(
                selectinload(Task.goal),
                selectinload(Task.pomodoro_sessions),
                selectinload(Task.time_blocks),
            )
            .where(Task.id == task_id, Task.user_id == self.user_id)
        )
        return result.scalars().first()

    async def list_all(self) -> list[Task]:
        result = await self.session.execute(
            select(Task)
            .options(
                selectinload(Task.goal),
                selectinload(Task.pomodoro_sessions),
                selectinload(Task.time_blocks),
            )
            .where(Task.user_id == self.user_id)
            .order_by(
                Task.today_order.asc().nulls_last(),
                Task.queue_order.asc().nulls_last(),
                Task.created_at.asc(),
            )
        )
        return list(result.scalars())

    async def delete(self, task: Task) -> None:
        await self.session.delete(task)

    async def count_goal_tasks(self, goal_id: UUID) -> int:
        result = await self.session.execute(
            select(func.count()).select_from(Task).where(
                Task.goal_id == goal_id,
                Task.user_id == self.user_id,
            )
        )
        return int(result.scalar_one())

    async def max_queue_order(self) -> int:
        result = await self.session.execute(
            select(func.max(Task.queue_order)).where(Task.user_id == self.user_id)
        )
        value = result.scalar_one()
        return int(value or 0)


TaskRepository = SqlAlchemyTaskRepository
