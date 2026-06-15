from __future__ import annotations

from uuid import UUID

from fastapi import APIRouter, Depends, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.identity import resolve_user_id
from app.api.deps import get_db_session, get_pomodoro_service, get_reschedule_service, get_task_service
from app.schemas.pomodoro import PomodoroSessionRead, PomodoroStartRequest, PomodoroStopRequest
from app.schemas.task import TaskActionResponse, TaskAnalytics, TaskCreate, TaskRead, TaskReorderRequest, TaskUpdate

router = APIRouter()


@router.post("", response_model=TaskRead, status_code=status.HTTP_201_CREATED)
async def create_task(
    payload: TaskCreate,
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> TaskRead:
    task_service = get_task_service(session, user_id)
    reschedule_service = get_reschedule_service(session, user_id)
    task = await task_service.create_task(payload)
    await session.flush()
    await reschedule_service.reschedule(trigger="task_created")
    await session.commit()
    return await task_service.serialize_task(task)


@router.get("", response_model=list[TaskRead])
async def list_tasks(
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> list[TaskRead]:
    service = get_task_service(session, user_id)
    tasks = await service.list_tasks()
    return [await service.serialize_task(task) for task in tasks]


@router.post("/reorder", response_model=list[TaskRead])
async def reorder_tasks(
    payload: TaskReorderRequest,
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> list[TaskRead]:
    task_service = get_task_service(session, user_id)
    reschedule_service = get_reschedule_service(session, user_id)
    tasks = await task_service.reorder_tasks(payload.tasks)
    await session.flush()
    await reschedule_service.reschedule(trigger="task_reordered")
    await session.commit()
    return [await task_service.serialize_task(task) for task in tasks]


@router.put("/{task_id}", response_model=TaskRead)
async def update_task(
    task_id: UUID,
    payload: TaskUpdate,
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> TaskRead:
    task_service = get_task_service(session, user_id)
    reschedule_service = get_reschedule_service(session, user_id)
    task = await task_service.update_task(task_id, payload)
    await session.flush()
    await reschedule_service.reschedule(trigger="task_updated")
    await session.commit()
    return await task_service.serialize_task(task)


@router.delete("/{task_id}")
async def delete_task(
    task_id: UUID,
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> dict[str, str]:
    task_service = get_task_service(session, user_id)
    reschedule_service = get_reschedule_service(session, user_id)
    response = await task_service.delete_task(task_id)
    await session.flush()
    await reschedule_service.reschedule(trigger="task_deleted")
    await session.commit()
    return response


@router.post("/{task_id}/start", response_model=PomodoroSessionRead)
async def start_pomodoro(
    task_id: UUID,
    payload: PomodoroStartRequest,
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> PomodoroSessionRead:
    service = get_pomodoro_service(session, user_id)
    item = await service.start(task_id, is_break=payload.is_break)
    await session.commit()
    return service.serialize(item)


@router.post("/{task_id}/stop", response_model=PomodoroSessionRead)
async def stop_pomodoro(
    task_id: UUID,
    payload: PomodoroStopRequest,
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> PomodoroSessionRead:
    service = get_pomodoro_service(session, user_id)
    item = await service.stop(task_id, ended_at=payload.ended_at)
    await session.commit()
    return service.serialize(item)


@router.get("/{task_id}/sessions", response_model=list[PomodoroSessionRead])
async def list_sessions(
    task_id: UUID,
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> list[PomodoroSessionRead]:
    service = get_pomodoro_service(session, user_id)
    items = await service.list_sessions(task_id)
    return [service.serialize(item) for item in items]


@router.get("/{task_id}/analytics", response_model=TaskAnalytics)
async def get_task_analytics(
    task_id: UUID,
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> TaskAnalytics:
    service = get_task_service(session, user_id)
    return await service.build_analytics(task_id)
