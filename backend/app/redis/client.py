from __future__ import annotations

import asyncio
import uuid
from contextlib import asynccontextmanager

from redis.asyncio import Redis
from redis.asyncio.connection import ConnectionPool
from redis.exceptions import RedisError

from app.core.config import settings
from app.core.exceptions import SchedulingBusyError, ServiceUnavailableError
from app.core.logging import get_logger

logger = get_logger(__name__)


class RedisManager:
    def __init__(self, url: str | None = None) -> None:
        self._url = url or settings.redis_url
        self._pool: ConnectionPool | None = None
        self._client: Redis | None = None
        self._init_lock = asyncio.Lock()
        # Fallback per-key asyncio locks used when Redis is not configured.
        # Keeps the reschedule service race-free in single-process deployments
        # without requiring a Redis instance.
        self._local_locks: dict[str, asyncio.Lock] = {}
        self._local_locks_guard = asyncio.Lock()

    async def initialize(self) -> None:
        if self._client is not None:
            return
        async with self._init_lock:
            if self._client is not None:
                return
            self._pool = ConnectionPool.from_url(
                self._url,
                decode_responses=True,
                max_connections=settings.redis_pool_max_connections,
                socket_timeout=settings.redis_socket_timeout_seconds,
                socket_connect_timeout=settings.redis_connect_timeout_seconds,
                health_check_interval=settings.redis_health_check_interval_seconds,
                retry_on_timeout=True,
            )
            self._client = Redis(connection_pool=self._pool)
            try:
                await self._client.ping()
            except Exception as exc:
                await self.close()
                raise ServiceUnavailableError(
                    "Redis startup check failed",
                    details={"error": str(exc)},
                ) from exc

    @property
    def client(self) -> Redis:
        if self._client is None:
            raise RuntimeError("RedisManager is not initialized")
        return self._client

    async def ping(self) -> bool:
        return bool(await self.execute(lambda client: client.ping(), operation="redis_ping"))

    async def startup_check(self) -> None:
        if not settings.redis_required:
            logger.info("redis_startup_skipped", extra={"context": {"required": False}})
            return
        await self.initialize()
        await self.ping()
        logger.info("redis_startup_ok")

    async def execute(self, func, *, operation: str) -> object:
        await self.initialize()
        attempts = settings.redis_operation_retries
        last_error: Exception | None = None
        for attempt in range(1, attempts + 1):
            try:
                return await func(self.client)
            except RedisError as exc:
                last_error = exc
                logger.warning(
                    "redis_operation_failed",
                    extra={
                        "context": {
                            "operation": operation,
                            "attempt": attempt,
                        }
                    },
                )
                await asyncio.sleep(settings.redis_retry_backoff_seconds * attempt)
        raise ServiceUnavailableError(
            "Redis operation failed",
            details={"operation": operation, "error": str(last_error)},
        )

    async def close(self) -> None:
        if self._client is not None:
            await self._client.aclose()
            self._client = None
        if self._pool is not None:
            await self._pool.aclose()
            self._pool = None

    async def is_healthy(self) -> bool:
        # If Redis is optional and never initialized, treat the system as
        # healthy so /ready still returns 200.
        if not settings.redis_required and self._client is None:
            return True
        try:
            return await self.ping()
        except Exception:
            return False

    async def acquire_lock(self, key: str, *, ttl_seconds: int) -> str | None:
        token = str(uuid.uuid4())
        acquired = await self.execute(
            lambda client: client.set(key, token, ex=ttl_seconds, nx=True),
            operation="redis_lock_acquire",
        )
        if acquired:
            return token
        return None

    async def release_lock(self, key: str, token: str) -> None:
        async def _release(client: Redis) -> int:
            script = """
            if redis.call('get', KEYS[1]) == ARGV[1] then
                return redis.call('del', KEYS[1])
            else
                return 0
            end
            """
            return int(await client.eval(script, 1, key, token))

        await self.execute(_release, operation="redis_lock_release")

    async def _get_local_lock(self, key: str) -> asyncio.Lock:
        async with self._local_locks_guard:
            lock = self._local_locks.get(key)
            if lock is None:
                lock = asyncio.Lock()
                self._local_locks[key] = lock
            return lock

    @asynccontextmanager
    async def lock(self, key: str, *, ttl_seconds: int):
        # When Redis is not required, use a process-local asyncio lock so the
        # reschedule pipeline stays serialized without needing a running Redis.
        if not settings.redis_required and self._client is None:
            local_lock = await self._get_local_lock(key)
            async with local_lock:
                yield
            return

        token = await self.acquire_lock(key, ttl_seconds=ttl_seconds)
        if token is None:
            raise SchedulingBusyError(details={"lock_key": key})
        try:
            yield
        finally:
            try:
                await self.release_lock(key, token)
            except Exception:
                logger.warning(
                    "redis_lock_release_failed",
                    extra={"context": {"lock_key": key}},
                )


redis_manager = RedisManager()
