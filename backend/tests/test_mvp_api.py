from datetime import datetime, timedelta, timezone

from fastapi.testclient import TestClient

from app.main import app
from app.storage.memory_store import memory_store

client = TestClient(app)


def setup_function() -> None:
    memory_store.reset()


def test_goal_task_toggle_and_stats_flow() -> None:
    goal_response = client.post(
        "/goals",
        json={
            "name": "Fitness",
            "priority": 3,
        },
    )
    assert goal_response.status_code == 201
    goal_id = goal_response.json()["id"]

    scheduled_time = (datetime.now(timezone.utc) + timedelta(hours=5)).isoformat()
    task_response = client.post(
        "/tasks",
        json={
            "title": "Gym Session",
            "duration": 60,
            "actual_time_spent": 0,
            "priority": 4,
            "goal_id": goal_id,
            "status": "pending",
            "scheduled_time": scheduled_time,
        },
    )
    assert task_response.status_code == 201
    task_id = task_response.json()["id"]
    assert task_response.json()["notification_enabled"] is True
    assert task_response.json()["alarm_enabled"] is False

    toggle_notification = client.patch(f"/tasks/{task_id}/toggle-notification")
    assert toggle_notification.status_code == 200
    assert toggle_notification.json()["task"]["notification_enabled"] is False

    toggle_alarm = client.patch(f"/tasks/{task_id}/toggle-alarm")
    assert toggle_alarm.status_code == 200
    assert toggle_alarm.json()["task"]["alarm_enabled"] is True

    complete_response = client.patch(f"/tasks/{task_id}/complete")
    assert complete_response.status_code == 200
    assert complete_response.json()["task"]["status"] == "completed"
    assert complete_response.json()["task"]["completed_at"] is not None

    schedule_response = client.get("/schedule")
    assert schedule_response.status_code == 200
    assert len(schedule_response.json()) >= 1

    stats_response = client.post("/stats/mvp", json={})
    assert stats_response.status_code == 200
    payload = stats_response.json()
    assert "summary" in payload
    assert "execution" in payload
    assert "quality" in payload
    assert "strategy" in payload
    assert "progress" in payload
    assert isinstance(payload["insights"], list)


def test_missing_task_returns_404() -> None:
    response = client.get("/tasks/does-not-exist")
    assert response.status_code == 404
