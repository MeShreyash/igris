from __future__ import annotations

from datetime import datetime, timedelta, timezone
from uuid import uuid4

from app.scheduler.constants import SchedulingWeights
from app.scheduler.heuristics import SchedulingHeuristics
from app.scheduler.models import (
    AdaptiveTask,
    FocusRequirement,
    FreeWindow,
    ProductivityZone,
    RecoveryMode,
    RecoveryState,
    SchedulingContext,
    SchedulingMetadata,
    UserProductivityProfile,
)
from app.scheduler.overflow_engine import OverflowEngine
from app.scheduler.recovery_engine import RecoveryEngine
from app.scheduler.workload_analyzer import WorkloadAnalyzer
from app.domain.task import EnergyLevel, TaskPriority, TaskStatus


def _task(
    *,
    title: str,
    priority: TaskPriority = TaskPriority.MEDIUM,
    duration: int = 60,
    deadline: datetime | None = None,
    context_key: str = "study",
    skip_count: int = 0,
    procrastination_score: float = 0.0,
) -> AdaptiveTask:
    now = datetime.now(timezone.utc)
    return AdaptiveTask(
        title=title,
        estimated_duration=duration,
        priority=priority,
        deadline=deadline,
        status=TaskStatus.PENDING,
        energy_level_required=EnergyLevel.MEDIUM,
        focus_requirement=FocusRequirement.MODERATE,
        created_at=now - timedelta(days=2),
        updated_at=now,
        scheduling_metadata=SchedulingMetadata(
            context_key=context_key,
            skip_count=skip_count,
            procrastination_score=procrastination_score,
        ),
    )


def _context(tasks: list[AdaptiveTask], *, recovery_state: RecoveryState | None = None) -> SchedulingContext:
    return SchedulingContext(
        tasks=tasks,
        profile=UserProductivityProfile(user_id=uuid4()),
        now=datetime.now(timezone.utc),
        recovery_state=recovery_state or RecoveryState(),
    )


def test_context_switch_penalty_lowers_otherwise_equal_score() -> None:
    heuristics = SchedulingHeuristics(SchedulingWeights())
    task = _task(title="Review algebra", context_key="quant")
    prior_same = _task(title="Quant recap", context_key="quant")
    prior_other = _task(title="Email cleanup", context_key="admin")
    window = FreeWindow(
        start_time=datetime.now(timezone.utc),
        end_time=datetime.now(timezone.utc) + timedelta(minutes=90),
        zone=ProductivityZone.STEADY,
    )
    context = _context([task])

    same_score = heuristics.score_task(
        task,
        context=context,
        prior_task=prior_same,
        window=window,
    )
    switched_score = heuristics.score_task(
        task,
        context=context,
        prior_task=prior_other,
        window=window,
    )

    assert switched_score.total < same_score.total


def test_recovery_engine_enters_recovery_when_skip_pressure_is_high() -> None:
    tasks = [
        _task(title="Task A", skip_count=3, procrastination_score=0.5),
        _task(title="Task B", skip_count=2, procrastination_score=0.4),
    ]
    context = SchedulingContext(
        tasks=tasks,
        profile=UserProductivityProfile(
            user_id=uuid4(),
            average_daily_completion_rate=0.42,
        ),
        now=datetime.now(timezone.utc),
    )

    state = RecoveryEngine().evaluate(context)

    assert state.mode == RecoveryMode.RECOVERY
    assert state.deep_work_cap_minutes == 90


def test_workload_analyzer_applies_density_and_deep_work_caps() -> None:
    analyzer = WorkloadAnalyzer()
    windows = [
        FreeWindow(
            start_time=datetime.now(timezone.utc),
            end_time=datetime.now(timezone.utc) + timedelta(minutes=180),
            zone=ProductivityZone.PEAK,
        ),
        FreeWindow(
            start_time=datetime.now(timezone.utc) + timedelta(minutes=240),
            end_time=datetime.now(timezone.utc) + timedelta(minutes=300),
            zone=ProductivityZone.RECOVERY,
        ),
    ]
    context = _context(
        [_task(title="Deep block", duration=90)],
        recovery_state=RecoveryState(
            mode=RecoveryMode.RECOVERY,
            density_multiplier=0.6,
            deep_work_cap_minutes=90,
        ),
    )

    snapshot = analyzer.analyze(context=context, windows=windows)

    assert snapshot.available_minutes == 240
    assert snapshot.productive_cap_minutes < snapshot.available_minutes
    assert snapshot.deep_work_cap_minutes == 90


def test_overflow_engine_marks_near_deadline_as_critical() -> None:
    task = _task(
        title="Critical submission",
        priority=TaskPriority.HIGH,
        deadline=datetime.now(timezone.utc) + timedelta(hours=8),
    )
    overflow = OverflowEngine().classify(task, _context([task]), reason="density_limit")

    assert overflow.overflow_type.value == "CRITICAL"
