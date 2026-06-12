from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import get_assistant_service, get_db_session
from app.schemas.assistant import AssistantChatRequest, AssistantChatResponse
from app.services.assistant_service import AssistantService

router = APIRouter()


@router.post("/chat", response_model=AssistantChatResponse)
async def assistant_chat(
    payload: AssistantChatRequest,
    session: AsyncSession = Depends(get_db_session),
) -> AssistantChatResponse:
    service = get_assistant_service(session)
    response = await service.chat(payload)
    await session.commit()
    return response
