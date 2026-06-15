from __future__ import annotations

from uuid import UUID

from fastapi import APIRouter, Depends, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.identity import resolve_user_id
from app.api.deps import get_db_session, get_goal_breakdown_service, get_goal_service
from app.schemas.goal import GoalCreate, GoalRead, GoalUpdate
from app.schemas.goal_breakdown import (
    GoalBreakdownRequest,
    GoalBreakdownResponse,
    GoalMaterializeRequest,
    GoalMaterializeResponse,
)

router = APIRouter()


@router.get("", response_model=list[GoalRead])
async def list_goals(
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> list[GoalRead]:
    service = get_goal_service(session, user_id)
    goals = await service.list_goals()
    return [GoalRead.model_validate(goal) for goal in goals]


@router.post("", response_model=GoalRead, status_code=status.HTTP_201_CREATED)
async def create_goal(
    payload: GoalCreate,
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> GoalRead:
    service = get_goal_service(session, user_id)
    goal = await service.create_goal(payload)
    await session.commit()
    return GoalRead.model_validate(goal)


@router.put("/{goal_id}", response_model=GoalRead)
async def update_goal(
    goal_id: UUID,
    payload: GoalUpdate,
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> GoalRead:
    service = get_goal_service(session, user_id)
    goal = await service.update_goal(goal_id, payload)
    await session.commit()
    return GoalRead.model_validate(goal)


@router.delete("/{goal_id}")
async def delete_goal(
    goal_id: UUID,
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> dict[str, str]:
    service = get_goal_service(session, user_id)
    response = await service.delete_goal(goal_id)
    await session.commit()
    return response


@router.post("/{goal_id}/breakdown", response_model=GoalBreakdownResponse)
async def preview_goal_breakdown(
    goal_id: UUID,
    payload: GoalBreakdownRequest,
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> GoalBreakdownResponse:
    service = get_goal_breakdown_service(session, user_id)
    goal, plan = await service.build_plan(
        goal_id,
        description=payload.description,
        metadata=payload.metadata,
    )
    return GoalBreakdownResponse(
        goal=GoalRead.model_validate(goal),
        plan=plan,
        objectives=plan.objectives,
        milestones=plan.milestones,
        suggested_tasks=plan.tasks,
    )


@router.post("/{goal_id}/breakdown/materialize", response_model=GoalMaterializeResponse)
async def materialize_goal_breakdown(
    goal_id: UUID,
    payload: GoalMaterializeRequest,
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> GoalMaterializeResponse:
    breakdown_service = get_goal_breakdown_service(session, user_id)
    goal, plan, created_tasks = await breakdown_service.materialize_tasks(
        goal_id,
        description=payload.description,
        metadata=payload.metadata,
        limit=payload.limit,
    )
    await session.commit()
    return GoalMaterializeResponse(
        goal=GoalRead.model_validate(goal),
        plan=plan,
        objectives=plan.objectives,
        milestones=plan.milestones,
        suggested_tasks=plan.tasks,
        created_tasks=created_tasks,
    )
