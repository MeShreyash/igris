from __future__ import annotations

from datetime import datetime, timezone

from fastapi import APIRouter, Depends, WebSocket, WebSocketDisconnect
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import get_db_session, get_reschedule_service, get_timeline_service
from app.schemas.reschedule import RescheduleRequest, RescheduleResponse
from app.schemas.timeline import DayScheduleRead
from app.services.realtime_service import timeline_hub

router = APIRouter()


@router.post("/reschedule", response_model=RescheduleResponse)
async def reschedule(
    payload: RescheduleRequest,
    session: AsyncSession = Depends(get_db_session),
) -> RescheduleResponse:
    service = get_reschedule_service(session)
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
) -> DayScheduleRead:
    service = get_timeline_service(session)
    return await service.get_day_schedule(datetime.now(timezone.utc).date())


@router.websocket("/timeline/ws")
async def timeline_ws(websocket: WebSocket) -> None:
    await timeline_hub.connect(websocket)
    try:
        while True:
            message = await websocket.receive_text()
            await timeline_hub.touch(websocket)
            if message.strip().lower() == "ping":
                await websocket.send_json({"type": "pong"})
    except WebSocketDisconnect:
        await timeline_hub.disconnect(websocket)
