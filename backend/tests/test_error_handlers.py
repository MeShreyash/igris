from fastapi.testclient import TestClient

from app.main import app


def test_unknown_route_uses_standard_error_shape() -> None:
    client = TestClient(app, raise_server_exceptions=False)
    response = client.get("/api/v1/does-not-exist", headers={"x-request-id": "test-request"})

    assert response.status_code == 404
    assert response.headers["x-request-id"] == "test-request"
    assert response.json() == {
        "success": False,
        "error": {
            "code": "http_error",
            "message": "Not Found",
            "details": {"status_code": 404},
        },
        "meta": {"request_id": "test-request"},
    }
