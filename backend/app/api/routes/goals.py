from __future__ import annotations

from uuid import UUID

from fastapi import APIRouter, Depends, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import (
    get_db_session,
    get_goal_breakdown_service,
    get_goal_service,
    get_reschedule_service,
)
from app.schemas.breakdown import GoalBreakdownApplyResult, GoalBreakdownOptions, GoalBreakdownPlan
from app.schemas.goal import GoalCreate, GoalRead, GoalUpdate
from app.services.goal_service import GoalService

router = APIRouter()


@router.get("", response_model=list[GoalRead])
async def list_goals(
    session: AsyncSession = Depends(get_db_session),
) -> list[GoalRead]:
    service = get_goal_service(session)
    goals = await service.list_goals()
    return [GoalRead.model_validate(goal) for goal in goals]


@router.post("", response_model=GoalRead, status_code=status.HTTP_201_CREATED)
async def create_goal(
    payload: GoalCreate,
    session: AsyncSession = Depends(get_db_session),
) -> GoalRead:
    service = get_goal_service(session)
    goal = await service.create_goal(payload)
    await session.commit()
    return GoalRead.model_validate(goal)


@router.put("/{goal_id}", response_model=GoalRead)
async def update_goal(
    goal_id: UUID,
    payload: GoalUpdate,
    session: AsyncSession = Depends(get_db_session),
) -> GoalRead:
    service = get_goal_service(session)
    goal = await service.update_goal(goal_id, payload)
    await session.commit()
    return GoalRead.model_validate(goal)


@router.delete("/{goal_id}")
async def delete_goal(
    goal_id: UUID,
    session: AsyncSession = Depends(get_db_session),
) -> dict[str, str]:
    service = get_goal_service(session)
    response = await service.delete_goal(goal_id)
    await session.commit()
    return response


@router.post("/{goal_id}/breakdown", response_model=GoalBreakdownPlan)
async def preview_goal_breakdown(
    goal_id: UUID,
    payload: GoalBreakdownOptions | None = None,
    session: AsyncSession = Depends(get_db_session),
) -> GoalBreakdownPlan:
    """Generate a preview plan (objectives, milestones, tasks) without saving."""
    service = get_goal_breakdown_service(session)
    return await service.preview(goal_id, payload or GoalBreakdownOptions())


@router.post("/{goal_id}/breakdown/apply", response_model=GoalBreakdownApplyResult)
async def apply_goal_breakdown(
    goal_id: UUID,
    payload: GoalBreakdownOptions | None = None,
    session: AsyncSession = Depends(get_db_session),
) -> GoalBreakdownApplyResult:
    """Generate the plan and persist its tasks, then rebuild the schedule."""
    breakdown_service = get_goal_breakdown_service(session)
    reschedule_service = get_reschedule_service(session)
    result = await breakdown_service.apply(goal_id, payload or GoalBreakdownOptions())
    await session.flush()
    await reschedule_service.reschedule()
    await session.commit()
    return result
