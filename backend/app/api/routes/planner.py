from __future__ import annotations

from datetime import datetime, timezone
from uuid import UUID

from fastapi import APIRouter, Depends, WebSocket, WebSocketDisconnect
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import get_db_session, get_reschedule_service, get_timeline_service
from app.core.identity import resolve_user_id, resolve_websocket_user_id
from app.schemas.reschedule import RescheduleRequest, RescheduleResponse
from app.schemas.timeline import DayScheduleRead
from app.services.realtime_service import timeline_hub

router = APIRouter()


@router.post("/reschedule", response_model=RescheduleResponse)
async def reschedule(
    payload: RescheduleRequest,
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> RescheduleResponse:
    service = get_reschedule_service(session, user_id)
    response = await service.reschedule(
        target_date=payload.target_date,
        horizon_days=payload.horizon_days,
        trigger="manual_reschedule",
    )
    await session.commit()
    return response


@router.get("/timeline/today", response_model=DayScheduleRead)
async def timeline_today(
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> DayScheduleRead:
    service = get_timeline_service(session, user_id)
    return await service.get_day_schedule(datetime.now(timezone.utc).date())


@router.websocket("/timeline/ws")
async def timeline_ws(
    websocket: WebSocket,
    user_id: UUID = Depends(resolve_websocket_user_id),
) -> None:
    await timeline_hub.connect(websocket, user_id)
    try:
        while True:
            message = await websocket.receive_text()
            await timeline_hub.touch(websocket)
            if message.strip().lower() == "ping":
                await websocket.send_json({"type": "pong"})
    except WebSocketDisconnect:
        await timeline_hub.disconnect(websocket)
