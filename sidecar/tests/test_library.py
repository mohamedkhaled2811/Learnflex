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
    films = tmp_path / "Films"
    write_video(films, "Inception.mkv")

    assert client.get("/library").json() == {"folders": [], "videos": [], "resume": None}

    added = client.post("/library/folders", json={"path": str(show)}).json()
    assert added["folders"] == [{"path": str(show), "name": "Show", "count": 4}]
    assert [v["file"] for v in added["videos"]] == [
        "S01E01.mkv", "S01E02.mkv", "S01E10.mkv", "S02E01.mkv"]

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
