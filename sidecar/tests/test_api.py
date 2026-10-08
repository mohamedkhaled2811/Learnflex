import json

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



def test_demo_progress_streams_sse():
    with client.stream("GET", "/demo/progress?seconds=0&steps=4", headers={"Authorization": "Bearer s3cret"}) as r:
        assert r.headers["content-type"].startswith("text/event-stream")
        body = "".join(r.iter_text())
    events = [json.loads(line[len("data: "):]) for line in body.splitlines() if line.startswith("data: ")]
    assert [e["progress"] for e in events] == [0, 0.25, 0.5, 0.75, 1]
