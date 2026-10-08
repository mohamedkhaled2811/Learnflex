from fastapi.testclient import TestClient

from main import create_app

client = TestClient(create_app("s3cret"))


def test_health_with_token():
    r = client.get("/health", headers={"Authorization": "Bearer s3cret"})
    assert r.status_code == 200
    assert r.json() == {"status": "ok"}


def test_missing_token_is_401():
    assert client.get("/health").status_code == 401


def test_wrong_token_is_401():
    assert client.get("/health", headers={"Authorization": "Bearer nope"}).status_code == 401

