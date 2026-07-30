from __future__ import annotations

from collections.abc import AsyncGenerator

from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.db.session import get_async_session
from app.engines.progress_engine import ProgressEngine
from app.engines.scoring_engine import ScoringEngine
from app.redis.client import redis_manager
from app.redis.keys import RedisKeys
from app.repositories.goal_repository import GoalRepository
from app.repositories.pomodoro_repository import PomodoroRepository
from app.repositories.task_repository import TaskRepository
from app.repositories.time_block_repository import TimeBlockRepository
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
from app.goal_breakdown.adaptation_engine import AdaptivePlanningEngine
from app.goal_breakdown.decomposition_engine import GoalDecompositionEngine
from app.goal_breakdown.intelligence import GoalIntelligenceEngine
from app.goal_breakdown.milestone_engine import MilestoneGenerationEngine
from app.goal_breakdown.momentum_engine import BehavioralMomentumEngine
from app.goal_breakdown.objective_engine import ObjectiveGenerationEngine
from app.goal_breakdown.orchestrator import GoalBreakdownOrchestrator
from app.goal_breakdown.progression_engine import ProgressiveDifficultyEngine
from app.goal_breakdown.task_generation_engine import TaskGenerationEngine
from app.goal_breakdown.workload_engine import WorkloadModelingEngine
from app.services.goal_breakdown_service import GoalBreakdownService
from app.services.goal_service import GoalService
from app.services.pomodoro_service import PomodoroService
from app.services.reschedule_service import RescheduleService
from app.services.assistant_service import AssistantService
from app.services.stats_service import StatsService
from app.services.task_service import TaskService
from app.services.timeline_service import TimelineService


async def get_db_session() -> AsyncGenerator[AsyncSession, None]:
    async for session in get_async_session():
        yield session


def get_goal_service(session: AsyncSession) -> GoalService:
    return GoalService(
        goal_repository=GoalRepository(session),
        task_repository=TaskRepository(session),
    )


def get_task_service(session: AsyncSession) -> TaskService:
    return TaskService(
        task_repository=TaskRepository(session),
        goal_repository=GoalRepository(session),
        pomodoro_repository=PomodoroRepository(session),
        scoring_engine=ScoringEngine(),
        progress_engine=ProgressEngine(),
    )


def get_pomodoro_service(session: AsyncSession) -> PomodoroService:
    return PomodoroService(
        task_repository=TaskRepository(session),
        pomodoro_repository=PomodoroRepository(session),
    )


def get_timeline_service(session: AsyncSession) -> TimelineService:
    return TimelineService(TimeBlockRepository(session))


def get_reschedule_service(session: AsyncSession) -> RescheduleService:
    weights = build_scheduling_weights()
    heuristics = SchedulingHeuristics(weights)
    workload_analyzer = WorkloadAnalyzer()
    timeline_builder = TimelineBuilder()
    task_placement_engine = TaskPlacementEngine(heuristics)
    return RescheduleService(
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


def get_stats_service(session: AsyncSession) -> StatsService:
    return StatsService(
        task_repository=TaskRepository(session),
        goal_repository=GoalRepository(session),
    )


def get_assistant_service(session: AsyncSession) -> AssistantService:
    return AssistantService(
        task_service=get_task_service(session),
        goal_service=get_goal_service(session),
        timeline_service=get_timeline_service(session),
        reschedule_service=get_reschedule_service(session),
    )


def build_goal_breakdown_orchestrator() -> GoalBreakdownOrchestrator:
    progression_engine = ProgressiveDifficultyEngine()
    return GoalBreakdownOrchestrator(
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


def get_goal_breakdown_service(session: AsyncSession) -> GoalBreakdownService:
    return GoalBreakdownService(
        orchestrator=build_goal_breakdown_orchestrator(),
        goal_service=get_goal_service(session),
        task_service=get_task_service(session),
    )
