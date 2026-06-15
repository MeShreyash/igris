from __future__ import annotations

from collections.abc import AsyncGenerator

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine

from app.core.config import settings
from app.models.base import Base
from app.models.enums import TaskStatus


engine = create_async_engine(
    settings.database_url,
    echo=settings.debug,
    future=True,
    pool_pre_ping=True,
    pool_size=settings.db_pool_size,
    max_overflow=settings.db_max_overflow,
    pool_timeout=settings.db_pool_timeout_seconds,
    pool_recycle=settings.db_pool_recycle_seconds,
)
AsyncSessionLocal = async_sessionmaker(bind=engine, expire_on_commit=False, class_=AsyncSession)


async def get_async_session() -> AsyncGenerator[AsyncSession, None]:
    async with AsyncSessionLocal() as session:
        yield session


async def init_db() -> None:
    if not settings.auto_create_tables:
        return

    async with engine.begin() as connection:
        await connection.run_sync(Base.metadata.create_all)
        await _sync_user_scope_columns(connection)
        await _sync_postgres_enums(connection)


async def _sync_user_scope_columns(connection) -> None:
    legacy_user = "00000000-0000-0000-0000-000000000001"
    for table in ("goals", "tasks", "time_blocks"):
        statements = (
            f"ALTER TABLE {table} ADD COLUMN IF NOT EXISTS user_id UUID",
            f"UPDATE {table} SET user_id = '{legacy_user}'::uuid WHERE user_id IS NULL",
            f"ALTER TABLE {table} ALTER COLUMN user_id SET NOT NULL",
            f"CREATE INDEX IF NOT EXISTS ix_{table}_user_id ON {table} (user_id)",
        )
        for statement in statements:
            await connection.execute(text(statement))


async def _sync_postgres_enums(connection) -> None:
    status_values = ", ".join(f"'{status.value}'" for status in TaskStatus)
    await connection.execute(
        text(
            f"""
            DO $$
            DECLARE
                enum_value text;
            BEGIN
                IF EXISTS (
                    SELECT 1
                    FROM pg_type
                    WHERE typname = 'task_status'
                ) THEN
                    FOREACH enum_value IN ARRAY ARRAY[{status_values}]
                    LOOP
                        BEGIN
                            EXECUTE format(
                                'ALTER TYPE task_status ADD VALUE IF NOT EXISTS %L',
                                enum_value
                            );
                        EXCEPTION
                            WHEN duplicate_object THEN NULL;
                        END;
                    END LOOP;
                END IF;
            END
            $$;
            """
        )
    )


async def check_db_connection() -> bool:
    async with engine.connect() as connection:
        await connection.execute(text("SELECT 1"))
    return True


async def close_db() -> None:
    await engine.dispose()
