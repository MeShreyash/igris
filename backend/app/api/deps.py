from __future__ import annotations

from collections.abc import AsyncGenerator
from uuid import UUID

from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.db.session import get_async_session
from app.engines.progress_engine import ProgressEngine
from app.engines.scoring_engine import ScoringEngine
from app.assistant import AssistantActionRouter, AssistantContextBuilder, AssistantIntentParser
from app.goal_breakdown import (
    AdaptivePlanningEngine,
    BehavioralMomentumEngine,
    GoalBreakdownOrchestrator,
    GoalDecompositionEngine,
    GoalIntelligenceEngine,
    MilestoneGenerationEngine,
    ObjectiveGenerationEngine,
    ProgressiveDifficultyEngine,
    TaskGenerationEngine,
    WorkloadModelingEngine,
)
from app.redis.client import redis_manager
from app.redis.keys import RedisKeys
from app.repositories.goal_repository import GoalRepository
from app.repositories.pomodoro_repository import PomodoroRepository
from app.repositories.task_repository import TaskRepository
from app.repositories.time_block_repository import TimeBlockRepository
from app.repositories.timeline_repository import RedisTimelineRepository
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
from app.services.goal_service import GoalService
from app.services.goal_breakdown_service import GoalBreakdownService
from app.services.pomodoro_service import PomodoroService
from app.services.reschedule_service import RescheduleService
from app.services.assistant_service import AssistantService
from app.services.stats_service import StatsService
from app.services.task_service import TaskService
from app.services.timeline_service import TimelineService


async def get_db_session() -> AsyncGenerator[AsyncSession, None]:
    async for session in get_async_session():
        yield session


def get_goal_service(session: AsyncSession, user_id: UUID) -> GoalService:
    return GoalService(
        goal_repository=GoalRepository(session, user_id),
        task_repository=TaskRepository(session, user_id),
    )


def get_goal_breakdown_service(session: AsyncSession, user_id: UUID) -> GoalBreakdownService:
    progression_engine = ProgressiveDifficultyEngine()
    orchestrator = GoalBreakdownOrchestrator(
        intelligence_engine=GoalIntelligenceEngine(),
        decomposition_engine=GoalDecompositionEngine(),
        objective_engine=ObjectiveGenerationEngine(),
        milestone_engine=MilestoneGenerationEngine(),
        progression_engine=progression_engine,
        task_generation_engine=TaskGenerationEngine(progression_engine),
        workload_engine=WorkloadModelingEngine(),
        momentum_engine=BehavioralMomentumEngine(),
        adaptation_engine=AdaptivePlanningEngine(),
    )
    return GoalBreakdownService(
        goal_service=get_goal_service(session, user_id),
        task_service=get_task_service(session, user_id),
        orchestrator=orchestrator,
    )


def get_task_service(session: AsyncSession, user_id: UUID) -> TaskService:
    return TaskService(
        task_repository=TaskRepository(session, user_id),
        goal_repository=GoalRepository(session, user_id),
        pomodoro_repository=PomodoroRepository(session, user_id),
        scoring_engine=ScoringEngine(),
        progress_engine=ProgressEngine(),
    )


def get_pomodoro_service(session: AsyncSession, user_id: UUID) -> PomodoroService:
    return PomodoroService(
        task_repository=TaskRepository(session, user_id),
        pomodoro_repository=PomodoroRepository(session, user_id),
    )


def get_timeline_service(session: AsyncSession, user_id: UUID) -> TimelineService:
    return TimelineService(
        TimeBlockRepository(session, user_id),
        RedisTimelineRepository(redis_manager, RedisKeys(settings.redis_prefix)),
        user_id,
    )


def get_reschedule_service(session: AsyncSession, user_id: UUID) -> RescheduleService:
    weights = build_scheduling_weights()
    heuristics = SchedulingHeuristics(weights)
    workload_analyzer = WorkloadAnalyzer()
    timeline_builder = TimelineBuilder()
    task_placement_engine = TaskPlacementEngine(heuristics)
    return RescheduleService(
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
        timeline_service=get_timeline_service(session, user_id),
        redis_manager=redis_manager,
        redis_keys=RedisKeys(settings.redis_prefix),
    )


def get_stats_service(session: AsyncSession, user_id: UUID) -> StatsService:
    return StatsService(
        task_repository=TaskRepository(session, user_id),
        goal_repository=GoalRepository(session, user_id),
    )


def get_assistant_service(session: AsyncSession, user_id: UUID) -> AssistantService:
    task_service = get_task_service(session, user_id)
    goal_service = get_goal_service(session, user_id)
    timeline_service = get_timeline_service(session, user_id)
    reschedule_service = get_reschedule_service(session, user_id)
    stats_service = get_stats_service(session, user_id)
    goal_breakdown_service = get_goal_breakdown_service(session, user_id)
    return AssistantService(
        task_service=task_service,
        context_builder=AssistantContextBuilder(
            task_service=task_service,
            goal_service=goal_service,
            timeline_service=timeline_service,
            stats_service=stats_service,
        ),
        intent_parser=AssistantIntentParser(),
        action_router=AssistantActionRouter(
            task_service=task_service,
            goal_service=goal_service,
            timeline_service=timeline_service,
            reschedule_service=reschedule_service,
            stats_service=stats_service,
            goal_breakdown_service=goal_breakdown_service,
        ),
    )
