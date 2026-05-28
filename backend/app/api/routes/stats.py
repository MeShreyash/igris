from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import get_db_session, get_stats_service
from app.schemas.stats import MvpStatsRequest, MvpStatsResponse
from app.services.stats_service import StatsService

router = APIRouter()


@router.post("/mvp", response_model=MvpStatsResponse)
async def get_mvp_stats(
    payload: MvpStatsRequest,
    session: AsyncSession = Depends(get_db_session),
) -> MvpStatsResponse:
    service = get_stats_service(session)
    return await service.build_mvp_stats(payload)


@router.get("/mvp/sample", response_model=MvpStatsResponse)
async def get_mvp_stats_sample(
    session: AsyncSession = Depends(get_db_session),
) -> MvpStatsResponse:
    service = get_stats_service(session)
    return await service.build_mvp_stats(MvpStatsRequest())
