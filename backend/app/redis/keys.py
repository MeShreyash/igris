from __future__ import annotations

from uuid import UUID


class RedisKeys:
    def __init__(self, prefix: str = "igris") -> None:
        self.prefix = prefix

    def task(self, task_id: UUID | str) -> str:
        return f"{self.prefix}:task:{task_id}"

    def goal(self, goal_id: UUID | str) -> str:
        return f"{self.prefix}:goal:{goal_id}"

    def user_tasks(self, user_id: UUID | str) -> str:
        return f"{self.prefix}:user:{user_id}:tasks"

    def user_goals(self, user_id: UUID | str) -> str:
        return f"{self.prefix}:user:{user_id}:goals"

    def task_stack(self, user_id: UUID | str) -> str:
        return f"{self.prefix}:user:{user_id}:task_stack"

    def task_scores(self, user_id: UUID | str) -> str:
        return f"{self.prefix}:user:{user_id}:task_scores"

    def timeline(self, user_id: UUID | str, date: str) -> str:
        return f"{self.prefix}:timeline:{user_id}:{date}"

    def timeline_blocks(self, user_id: UUID | str, date: str) -> str:
        return f"{self.prefix}:timeline_blocks:{user_id}:{date}"

    def schedule_revision(self, user_id: UUID | str, date: str) -> str:
        return f"{self.prefix}:schedule_revision:{user_id}:{date}"

    def stats_daily(self, user_id: UUID | str, date: str) -> str:
        return f"{self.prefix}:stats:{user_id}:{date}"

    def assistant_memory(self, user_id: UUID | str) -> str:
        return f"{self.prefix}:assistant:memory:{user_id}"

    def notification(self, notification_id: UUID | str) -> str:
        return f"{self.prefix}:notification:{notification_id}"

    def ws_sessions(self, user_id: UUID | str) -> str:
        return f"{self.prefix}:ws:sessions:{user_id}"

    def lock(self, scope: str, identifier: str) -> str:
        return f"{self.prefix}:lock:{scope}:{identifier}"

    def stream(self, stream_name: str) -> str:
        return stream_name if stream_name.startswith(self.prefix) else f"{self.prefix}:queue:{stream_name}"
