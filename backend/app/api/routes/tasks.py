from fastapi import APIRouter, Depends, status

from app.api.deps import get_store
from app.schemas.task import TaskActionResponse, TaskCreate, TaskRead, TaskUpdate
from app.services.task_service import TaskService
from app.storage.memory_store import MemoryStore

router = APIRouter()


@router.get("", response_model=list[TaskRead])
def list_tasks(store: MemoryStore = Depends(get_store)) -> list[TaskRead]:
    tasks = TaskService(store).list_tasks()
    return [TaskRead.model_validate(task) for task in tasks]


@router.get("/{task_id}", response_model=TaskRead)
def get_task(
    task_id: str,
    store: MemoryStore = Depends(get_store),
) -> TaskRead:
    task = TaskService(store).get_task(task_id)
    return TaskRead.model_validate(task)


@router.post("", response_model=TaskRead, status_code=status.HTTP_201_CREATED)
def create_task(
    payload: TaskCreate,
    store: MemoryStore = Depends(get_store),
) -> TaskRead:
    task = TaskService(store).create_task(payload)
    return TaskRead.model_validate(task)


@router.put("/{task_id}", response_model=TaskRead)
def update_task(
    task_id: str,
    payload: TaskUpdate,
    store: MemoryStore = Depends(get_store),
) -> TaskRead:
    task = TaskService(store).update_task(task_id, payload)
    return TaskRead.model_validate(task)


@router.delete("/{task_id}")
def delete_task(
    task_id: str,
    store: MemoryStore = Depends(get_store),
) -> dict[str, str]:
    return TaskService(store).delete_task(task_id)


@router.patch("/{task_id}/complete", response_model=TaskActionResponse)
def complete_task(
    task_id: str,
    store: MemoryStore = Depends(get_store),
) -> TaskActionResponse:
    task = TaskService(store).complete_task(task_id)
    return TaskActionResponse(message="Task marked complete", task=TaskRead.model_validate(task))


@router.patch("/{task_id}/skip", response_model=TaskActionResponse)
def skip_task(
    task_id: str,
    store: MemoryStore = Depends(get_store),
) -> TaskActionResponse:
    task = TaskService(store).skip_task(task_id)
    return TaskActionResponse(message="Task marked skipped", task=TaskRead.model_validate(task))


@router.patch("/{task_id}/toggle-notification", response_model=TaskActionResponse)
def toggle_notification(
    task_id: str,
    store: MemoryStore = Depends(get_store),
) -> TaskActionResponse:
    task = TaskService(store).toggle_notification(task_id)
    return TaskActionResponse(message="Notification setting updated", task=TaskRead.model_validate(task))


@router.patch("/{task_id}/toggle-alarm", response_model=TaskActionResponse)
def toggle_alarm(
    task_id: str,
    store: MemoryStore = Depends(get_store),
) -> TaskActionResponse:
    task = TaskService(store).toggle_alarm(task_id)
    return TaskActionResponse(message="Alarm setting updated", task=TaskRead.model_validate(task))
