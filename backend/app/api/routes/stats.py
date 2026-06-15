from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession
from uuid import UUID

from app.core.identity import resolve_user_id
from app.api.deps import get_db_session, get_stats_service
from app.schemas.stats import MvpStatsRequest, MvpStatsResponse
from app.services.stats_service import StatsService

router = APIRouter()


@router.post("/mvp", response_model=MvpStatsResponse)
async def get_mvp_stats(
    payload: MvpStatsRequest,
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> MvpStatsResponse:
    service = get_stats_service(session, user_id)
    return await service.build_mvp_stats(payload)


@router.get("/mvp/sample", response_model=MvpStatsResponse)
async def get_mvp_stats_sample(
    session: AsyncSession = Depends(get_db_session),
    user_id: UUID = Depends(resolve_user_id),
) -> MvpStatsResponse:
    service = get_stats_service(session, user_id)
    return await service.build_mvp_stats(MvpStatsRequest())
