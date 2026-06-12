from app.api.router import api_router


def test_current_backend_routes_are_registered() -> None:
    paths = {route.path for route in api_router.routes}

    assert "/goals" in paths
    assert "/goals/{goal_id}/breakdown" in paths
    assert "/goals/{goal_id}/breakdown/materialize" in paths
    assert "/tasks" in paths
    assert "/reschedule" in paths
    assert "/timeline/today" in paths
    assert "/stats/mvp" in paths
    assert "/assistant/chat" in paths
