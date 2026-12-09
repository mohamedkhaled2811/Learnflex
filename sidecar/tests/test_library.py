def write_video(folder, name, content=None):
    """A fake video whose bytes differ per name, so two files never share a media id."""
    path = folder / name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes((content or name.encode()) * 100)
    return path


def test_a_library_is_every_video_under_the_added_folders(client, tmp_path):
    show = tmp_path / "Show"
    season = show / "Season 1"
    for name in ("S01E10.mkv", "S01E02.mkv", "S01E01.mkv"):
        write_video(season, name)
    write_video(show / "Season 2", "S02E01.mkv")
    (season / "S01E01.srt").write_text("1\n00:00:01,000 --> 00:00:02,000\nHi\n")
    (season / "notes.txt").write_text("not a video")
    (season / ".hidden").mkdir()
    write_video(season / ".hidden", "S01E99.mkv")
    write_video(season, ".S01E98.mkv")
    films = tmp_path / "Films"
    write_video(films, "Inception.mkv")

    assert client.get("/library").json() == {"folders": [], "videos": [], "resume": None, "probing": False}

    added = client.post("/library/folders", json={"path": str(show)}).json()
    assert added["folders"] == [{"path": str(show), "name": "Show", "count": 4}]
    assert [v["file"] for v in added["videos"]] == [
        "S01E01.mkv", "S01E02.mkv", "S01E10.mkv", "S02E01.mkv"]
    # Fake files are not videos ffmpeg can read, so no still is taken.
    assert [v["thumbnail"] for v in added["videos"]] == [None] * 4

    both = client.post("/library/folders", json={"path": str(films)}).json()
    assert [f["name"] for f in both["folders"]] == ["Show", "Films"]
    assert [v["file"] for v in both["videos"]][-1] == "Inception.mkv"


def test_the_library_carries_progress_and_the_video_to_resume(client, tmp_path):
    season = tmp_path / "Show" / "Season 1"
    first = write_video(season, "S01E01.mkv")
    second = write_video(season, "S01E02.mkv")
    client.post("/library/folders", json={"path": str(tmp_path / "Show")})

    opened = client.post("/media/open", json={"path": str(first)}).json()
    client.put(f"/media/{opened['media_id']}/position", json={"position_ms": 0, "finished": True})
    opened = client.post("/media/open", json={"path": str(second)}).json()
    client.put(f"/media/{opened['media_id']}/position", json={"position_ms": 30_000})

    shown = client.get("/library").json()
    assert [v["episode"] for v in shown["videos"]] == [1, 2]
    assert [v["status"] for v in shown["videos"]] == ["watched", "progress"]
    assert [v["has_subtitles"] for v in shown["videos"]] == [False, False]
    assert shown["resume"]["path"] == str(second)


def test_a_folder_added_twice_is_read_once(client, tmp_path):
    film = write_video(tmp_path / "Films", "Inception.mkv")

    client.post("/library/folders", json={"path": str(tmp_path / "Films")})
    shown = client.post("/library/folders", json={"path": str(tmp_path / "Films")}).json()

    assert len(shown["folders"]) == 1
    assert [v["path"] for v in shown["videos"]] == [str(film)]


def test_a_nested_folder_is_not_listed_twice(client, tmp_path):
    write_video(tmp_path / "Films" / "Noir", "Inception.mkv")
    client.post("/library/folders", json={"path": str(tmp_path / "Films")})
    shown = client.post("/library/folders", json={"path": str(tmp_path / "Films" / "Noir")}).json()

    assert [v["file"] for v in shown["videos"]] == ["Inception.mkv"]


def test_a_folder_the_library_no_longer_reads_is_forgotten(client, tmp_path):
    write_video(tmp_path / "Films", "Inception.mkv")
    write_video(tmp_path / "Shows", "S01E01.mkv")
    client.post("/library/folders", json={"path": str(tmp_path / "Films")})
    client.post("/library/folders", json={"path": str(tmp_path / "Shows")})

    left = client.delete("/library/folders", params={"path": str(tmp_path / "Films")}).json()

    assert [f["name"] for f in left["folders"]] == ["Shows"]
    assert [v["file"] for v in left["videos"]] == ["S01E01.mkv"]


def test_a_folder_that_is_not_one_is_refused(client, tmp_path):
    response = client.post("/library/folders", json={"path": str(tmp_path / "nope")})
    assert response.status_code == 422


def test_a_failed_probe_is_asked_again_and_a_good_one_is_kept(tmp_path, monkeypatch):
    from controllers import library_controller
    from controllers.library_controller import LibraryController

    answers = [{"error": "ffprobe timed out"}, {"duration_s": 60.0}]
    asked = []

    def probe(path):
        asked.append(path)
        return answers[len(asked) - 1]

    monkeypatch.setattr(library_controller, "probe", probe)
    video = write_video(tmp_path, "S01E01.mkv")
    library = LibraryController(None, None, None, tmp_path)

    assert library._probe(video) == {"error": "ffprobe timed out"}
    assert library._probe(video) == {"duration_s": 60.0}
    assert library._probe(video) == {"duration_s": 60.0}
    assert len(asked) == 2


def test_a_library_answers_while_probing_and_keeps_the_answers(client, tmp_path, monkeypatch):
    import threading
    import time

    from controllers import library_controller
    from controllers.library_controller import LibraryController

    release = threading.Event()
    asked = []

    def blocked_probe(path):
        asked.append(path)
        release.wait(10)
        return {"duration_s": 60.0, "streams": []}

    monkeypatch.setattr(library_controller, "probe", blocked_probe)
    film = write_video(tmp_path / "Films", "Inception.mkv")

    added = client.post("/library/folders", json={"path": str(tmp_path / "Films")}).json()
    assert added["probing"] is True
    assert added["videos"][0]["duration_ms"] is None

    release.set()
    shown = {}
    for _ in range(200):
        shown = client.get("/library").json()
        if not shown["probing"]:
            break
        time.sleep(0.05)
    assert shown["probing"] is False
    assert shown["videos"][0]["duration_ms"] == 60_000
    assert len(asked) == 1

    def never(path):
        raise AssertionError("probed again")

    monkeypatch.setattr(library_controller, "probe", never)
    fresh = LibraryController(None, None, None, tmp_path / "thumbnails")
    assert fresh._probe(film) == {"duration_s": 60.0, "streams": []}
