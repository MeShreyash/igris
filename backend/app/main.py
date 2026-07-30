from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI, Response, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, ORJSONResponse
from fastapi.staticfiles import StaticFiles
from apscheduler.schedulers.asyncio import AsyncIOScheduler
from apscheduler.triggers.cron import CronTrigger

from app.api.errors import register_exception_handlers
from app.api.middleware import register_http_middleware
from app.api.router import api_router
from app.core.config import settings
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
from app.services.realtime_service import timeline_hub
from app.services.timeline_service import TimelineService

configure_logging()
logger = get_logger(__name__)

scheduler = AsyncIOScheduler(timezone="UTC")


async def _daily_refresh() -> None:
    async with AsyncSessionLocal() as session:
        weights = build_scheduling_weights()
        heuristics = SchedulingHeuristics(weights)
        workload_analyzer = WorkloadAnalyzer()
        timeline_builder = TimelineBuilder()
        task_placement_engine = TaskPlacementEngine(heuristics)
        service = RescheduleService(
            task_repository=TaskRepository(session),
            time_block_repository=TimeBlockRepository(session),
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
            timeline_service=TimelineService(TimeBlockRepository(session)),
            redis_manager=redis_manager,
            redis_keys=RedisKeys(settings.redis_prefix),
        )
        await service.reschedule()
        await session.commit()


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
    version="0.2.0",
    lifespan=lifespan,
    default_response_class=ORJSONResponse,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origins or ["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(api_router, prefix=settings.api_v1_prefix)
register_http_middleware(app)
register_exception_handlers(app)

# Serve the bundled single-page webapp so `python -m uvicorn app.main:app` gives
# the user a working UI at http://127.0.0.1:8000/ without any frontend build.
_WEBUI_DIR = Path(__file__).resolve().parent.parent / "webui"
if _WEBUI_DIR.exists():
    app.mount(
        "/assets",
        StaticFiles(directory=_WEBUI_DIR / "assets", check_dir=False),
        name="assets",
    )

    @app.get("/", include_in_schema=False)
    async def serve_index() -> FileResponse:
        return FileResponse(_WEBUI_DIR / "index.html")

    @app.get("/favicon.ico", include_in_schema=False)
    async def favicon() -> Response:
        icon = _WEBUI_DIR / "favicon.ico"
        if icon.exists():
            return FileResponse(icon)
        return Response(status_code=204)


@app.get("/health", tags=["health"])
def health_check() -> dict[str, object]:
    return {"status": "ok"}


@app.get("/ready", tags=["health"])
async def readiness_check(response: Response) -> dict[str, object]:
    redis_ok = await redis_manager.is_healthy()
    db_ok = True
    if settings.require_database:
        try:
            db_ok = await check_db_connection()
        except Exception:
            db_ok = False
    readiness_status = "ready" if redis_ok and db_ok else "degraded"
    if readiness_status != "ready":
        response.status_code = status.HTTP_503_SERVICE_UNAVAILABLE
    return {
        "status": readiness_status,
        "redis": redis_ok,
        "database": db_ok,
    }
