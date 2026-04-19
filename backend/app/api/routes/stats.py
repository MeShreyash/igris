from fastapi import APIRouter, Depends

from app.api.deps import get_store
from app.schemas.stats import MvpStatsRequest, MvpStatsResponse
from app.services.stats_service import StatsService
from app.storage.memory_store import MemoryStore

router = APIRouter()


@router.post("/mvp", response_model=MvpStatsResponse)
def get_mvp_stats(
    payload: MvpStatsRequest,
    store: MemoryStore = Depends(get_store),
) -> MvpStatsResponse:
    return StatsService(store).build_mvp_stats(payload)


@router.get("/mvp/sample", response_model=MvpStatsResponse)
def get_mvp_stats_sample(store: MemoryStore = Depends(get_store)) -> MvpStatsResponse:
    return StatsService(store).build_mvp_stats(MvpStatsRequest())
