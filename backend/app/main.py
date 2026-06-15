from contextlib import asynccontextmanager

from fastapi import FastAPI, Response, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import ORJSONResponse
from apscheduler.schedulers.asyncio import AsyncIOScheduler
from apscheduler.triggers.cron import CronTrigger
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.errors import register_exception_handlers
from app.api.middleware import register_http_middleware
from app.api.responses import success_response
from app.api.router import api_router
from app.core.config import settings
from app.core.identity import SYSTEM_USER_ID
from app.core.logging import configure_logging, get_logger
from app.db.session import AsyncSessionLocal, check_db_connection, close_db, init_db
from app.redis.client import redis_manager
from app.redis.keys import RedisKeys
from app.scheduler.constants import build_scheduling_weights
from app.scheduler.heuristics import SchedulingHeuristics
from app.scheduler.orchestrator import AdaptiveSchedulingOrchestrator
from app.scheduler.overflow_engine import OverflowEngine
from app.scheduler.recovery_engine import RecoveryEngine
from app.scheduler.runtime import AdaptiveScheduleRuntime
from app.scheduler.sqlalchemy_bridge import SqlAlchemySchedulingBridge
from app.scheduler.task_placement_engine import TaskPlacementEngine
from app.scheduler.time_block_manager import TimeBlockManager
from app.scheduler.timeline_builder import TimelineBuilder
from app.scheduler.workload_analyzer import WorkloadAnalyzer
from app.services.reschedule_service import RescheduleService
from app.repositories.task_repository import TaskRepository
from app.repositories.time_block_repository import TimeBlockRepository
from app.repositories.timeline_repository import RedisTimelineRepository
from app.models.task import Task
from app.services.realtime_service import timeline_hub
from app.services.timeline_service import TimelineService

configure_logging()
logger = get_logger(__name__)

scheduler = AsyncIOScheduler(timezone="UTC")


async def _daily_refresh() -> None:
    async with AsyncSessionLocal() as session:
        user_ids = list((await session.execute(select(Task.user_id).distinct())).scalars())
        for user_id in user_ids or [SYSTEM_USER_ID]:
            await _refresh_user_schedule(session, user_id)
        await session.commit()


async def _refresh_user_schedule(session: AsyncSession, user_id) -> None:
    weights = build_scheduling_weights()
    heuristics = SchedulingHeuristics(weights)
    workload_analyzer = WorkloadAnalyzer()
    timeline_builder = TimelineBuilder()
    task_placement_engine = TaskPlacementEngine(heuristics)
    service = RescheduleService(
            task_repository=TaskRepository(session, user_id),
            time_block_repository=TimeBlockRepository(session, user_id),
            adaptive_runtime=AdaptiveScheduleRuntime(
                bridge=SqlAlchemySchedulingBridge(),
                orchestrator=AdaptiveSchedulingOrchestrator(
                    heuristics=heuristics,
                    overflow_engine=OverflowEngine(),
                    recovery_engine=RecoveryEngine(),
                    workload_analyzer=workload_analyzer,
                    timeline_builder=timeline_builder,
                    task_placement_engine=task_placement_engine,
                ),
                timeline_builder=timeline_builder,
                workload_analyzer=workload_analyzer,
                placement_engine=task_placement_engine,
                time_block_manager=TimeBlockManager(),
            ),
            timeline_service=TimelineService(
                TimeBlockRepository(session, user_id),
                RedisTimelineRepository(redis_manager, RedisKeys(settings.redis_prefix)),
                user_id,
            ),
            redis_manager=redis_manager,
            redis_keys=RedisKeys(settings.redis_prefix),
    )
    await service.reschedule(trigger="daily_refresh")


@asynccontextmanager
async def lifespan(_: FastAPI):
    logger.info("startup_begin", extra={"context": {"environment": settings.app_env}})
    await redis_manager.startup_check()
    await init_db()
    if settings.require_database:
        await check_db_connection()
    await timeline_hub.start()
    scheduler.add_job(_daily_refresh, CronTrigger(hour=4, minute=0), id="daily-refresh", replace_existing=True)
    scheduler.start()
    try:
        yield
    finally:
        scheduler.shutdown(wait=False)
        await timeline_hub.stop()
        await redis_manager.close()
        await close_db()
        logger.info("shutdown_complete")

app = FastAPI(
    title="Igris Backend",
    version=settings.api_version,
    lifespan=lifespan,
    default_response_class=ORJSONResponse,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origins or ["*"],
    allow_credentials=bool(settings.cors_origins) and "*" not in settings.cors_origins,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(api_router, prefix=settings.api_v1_prefix)
register_http_middleware(app)
register_exception_handlers(app)


def _build_health_payload(*, redis_connected: bool, database_connected: bool) -> dict[str, object]:
    dependencies_ok = redis_connected and database_connected
    return {
        "status": "ok" if dependencies_ok else "degraded",
        "environment": settings.app_env,
        "redis": "connected" if redis_connected else "disconnected",
        "database": "connected" if database_connected else "disconnected",
        "version": settings.api_version,
    }


@app.get("/health", tags=["health"])
async def health_check() -> dict[str, object]:
    redis_ok, db_ok = await _dependency_health()
    payload = _build_health_payload(
        redis_connected=redis_ok,
        database_connected=db_ok,
    )
    return {
        **payload,
        **success_response(payload),
    }


@app.get("/ready", tags=["health"])
async def readiness_check(response: Response) -> dict[str, object]:
    redis_ok, db_ok = await _dependency_health()
    readiness_status = "ready" if redis_ok and db_ok else "degraded"
    if readiness_status != "ready":
        response.status_code = status.HTTP_503_SERVICE_UNAVAILABLE
    payload = {
        "status": readiness_status,
        "environment": settings.app_env,
        "redis": "connected" if redis_ok else "disconnected",
        "database": "connected" if db_ok else "disconnected",
        "version": settings.api_version,
    }
    return {
        **payload,
        **success_response(payload),
    }


async def _dependency_health() -> tuple[bool, bool]:
    redis_ok = await redis_manager.is_healthy()
    db_ok = True
    if settings.require_database:
        try:
            db_ok = await check_db_connection()
        except Exception:
            logger.warning("database_health_check_failed", exc_info=True)
            db_ok = False
    return redis_ok, db_ok
