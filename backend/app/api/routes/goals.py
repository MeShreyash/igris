from fastapi import APIRouter, Depends, status

from app.api.deps import get_store
from app.schemas.goal import GoalCreate, GoalRead, GoalUpdate
from app.services.goal_service import GoalService
from app.storage.memory_store import MemoryStore

router = APIRouter()


@router.get("", response_model=list[GoalRead])
def list_goals(store: MemoryStore = Depends(get_store)) -> list[GoalRead]:
    goals = GoalService(store).list_goals()
    return [GoalRead.model_validate(goal) for goal in goals]


@router.post("", response_model=GoalRead, status_code=status.HTTP_201_CREATED)
def create_goal(
    payload: GoalCreate,
    store: MemoryStore = Depends(get_store),
) -> GoalRead:
    goal = GoalService(store).create_goal(payload)
    return GoalRead.model_validate(goal)


@router.put("/{goal_id}", response_model=GoalRead)
def update_goal(
    goal_id: str,
    payload: GoalUpdate,
    store: MemoryStore = Depends(get_store),
) -> GoalRead:
    goal = GoalService(store).update_goal(goal_id, payload)
    return GoalRead.model_validate(goal)


@router.delete("/{goal_id}")
def delete_goal(
    goal_id: str,
    store: MemoryStore = Depends(get_store),
) -> dict[str, str]:
    return GoalService(store).delete_goal(goal_id)
