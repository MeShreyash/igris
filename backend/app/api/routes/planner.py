from datetime import datetime, timezone

from fastapi import APIRouter, Depends, Query

from app.api.deps import get_store
from app.schemas.planner import ScheduleResponse
from app.schemas.task import TaskRead
from app.services.schedule_service import ScheduleService
from app.storage.memory_store import MemoryStore

router = APIRouter()


@router.get("", response_model=list[TaskRead])
def list_scheduled_tasks(store: MemoryStore = Depends(get_store)) -> list[TaskRead]:
    return ScheduleService(store).get_all_scheduled()


@router.get("/today", response_model=ScheduleResponse)
def get_today_schedule(store: MemoryStore = Depends(get_store)) -> ScheduleResponse:
    return ScheduleService(store).get_schedule(datetime.now(timezone.utc).date())


@router.get("/by-date", response_model=ScheduleResponse)
def get_schedule_by_date(
    day: str = Query(..., description="Date in YYYY-MM-DD format"),
    store: MemoryStore = Depends(get_store),
) -> ScheduleResponse:
    target_date = datetime.fromisoformat(day).date()
    return ScheduleService(store).get_schedule(target_date)
