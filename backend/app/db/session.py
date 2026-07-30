from __future__ import annotations

from collections.abc import AsyncGenerator

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine

from app.core.config import settings
from app.models.base import Base


def _build_engine():
    """Build an async engine with args appropriate for the target DB.

    SQLite (aiosqlite) does not support the pool_size / max_overflow /
    pool_timeout kwargs that Postgres uses, so we branch on the driver
    to keep a single codepath that works for both SQLite (out-of-the-box)
    and Postgres (production).
    """
    common_kwargs: dict = {
        "echo": settings.debug,
        "future": True,
        "pool_pre_ping": True,
    }
    if settings.is_sqlite:
        return create_async_engine(settings.database_url, **common_kwargs)
    return create_async_engine(
        settings.database_url,
        **common_kwargs,
        pool_size=settings.db_pool_size,
        max_overflow=settings.db_max_overflow,
        pool_timeout=settings.db_pool_timeout_seconds,
        pool_recycle=settings.db_pool_recycle_seconds,
    )


engine = _build_engine()
AsyncSessionLocal = async_sessionmaker(bind=engine, expire_on_commit=False, class_=AsyncSession)


async def get_async_session() -> AsyncGenerator[AsyncSession, None]:
    async with AsyncSessionLocal() as session:
        yield session


async def init_db() -> None:
    if not settings.auto_create_tables:
        return

    async with engine.begin() as connection:
        await connection.run_sync(Base.metadata.create_all)


async def check_db_connection() -> bool:
    async with engine.connect() as connection:
        await connection.execute(text("SELECT 1"))
    return True


async def close_db() -> None:
    await engine.dispose()
