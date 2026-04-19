from fastapi import APIRouter, Depends

from app.api.deps import get_store
from app.schemas.assistant import AssistantChatRequest, AssistantChatResponse
from app.services.assistant_service import AssistantService
from app.storage.memory_store import MemoryStore

router = APIRouter()


@router.post("/chat", response_model=AssistantChatResponse)
def assistant_chat(
    payload: AssistantChatRequest,
    store: MemoryStore = Depends(get_store),
) -> AssistantChatResponse:
    return AssistantService(store).chat(payload)
