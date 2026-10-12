def test_health_with_token(client):
    r = client.get("/health")
    assert r.status_code == 200
    body = r.json()
    assert body["status"] == "ok"
    assert body["instance_id"] and body["pid"] == client.app.state.pid


def test_missing_token_is_401(client):
    assert client.get("/health", headers={"Authorization": ""}).status_code == 401


def test_wrong_token_is_401(client):
    assert client.get("/health", headers={"Authorization": "Bearer nope"}).status_code == 401


def test_position_survives_rename(client, tmp_path):
    movie = tmp_path / "Movie.mkv"
    movie.write_bytes(b"x" * 1000)
    first = client.post("/media/open", json={"path": str(movie)}).json()
    assert first["last_position_ms"] == 0
    assert first["title"] == "Movie"

    assert client.put(f"/media/{first['media_id']}/position", json={"position_ms": 61_000}).status_code == 200

    renamed = movie.rename(tmp_path / "Renamed.mkv")
    again = client.post("/media/open", json={"path": str(renamed)}).json()
    assert again["media_id"] == first["media_id"]
    assert again["last_position_ms"] == 61_000


def test_open_missing_file_is_404(client, tmp_path):
    assert client.post("/media/open", json={"path": str(tmp_path / "nope.mkv")}).status_code == 404


def test_position_for_unknown_media_is_404(client):
    assert client.put("/media/abc/position", json={"position_ms": 1}).status_code == 404


def test_subtitle_offset_is_saved_per_file(client, tmp_path):
    movie = tmp_path / "Movie.mkv"
    movie.write_bytes(b"x" * 1000)
    media = client.post("/media/open", json={"path": str(movie)}).json()
    assert media["subtitle_offset_ms"] == 0
    assert client.put(f"/media/{media['media_id']}/offset", json={"offset_ms": -300}).status_code == 200
    assert client.post("/media/open", json={"path": str(movie)}).json()["subtitle_offset_ms"] == -300
