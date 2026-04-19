from fastapi import APIRouter

from app.api.routes import assistant, goals, planner, stats, tasks

api_router = APIRouter()
api_router.include_router(goals.router, prefix="/goals", tags=["goals"])
api_router.include_router(tasks.router, prefix="/tasks", tags=["tasks"])
api_router.include_router(planner.router, prefix="/schedule", tags=["schedule"])
api_router.include_router(stats.router, prefix="/stats", tags=["stats"])
api_router.include_router(assistant.router, prefix="/assistant", tags=["assistant"])
