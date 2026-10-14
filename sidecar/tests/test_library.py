def test_library_lists_a_folder_and_remembers_it(client, tmp_path):
    show = tmp_path / "Show"
    season = show / "Season 1"
    season.mkdir(parents=True)
    (show / "Season 2").mkdir()
    (show / "Season 2" / "S02E01.mkv").write_bytes(b"z" * 100)
    for name, content in [("S01E10.mkv", b"a"), ("S01E02.mkv", b"b"), ("S01E01.mkv", b"c")]:
        (season / name).write_bytes(content * 100)
    (season / "S01E01.srt").write_text("1\n00:00:01,000 --> 00:00:02,000\nHi\n")
    (season / "notes.txt").write_text("not a video")

    assert client.get("/library").json() == {"path": None}

    first = client.post("/media/open", json={"path": str(season / "S01E01.mkv")}).json()
    client.put(f"/media/{first['media_id']}/position", json={"position_ms": 0, "finished": True})
    second = client.post("/media/open", json={"path": str(season / "S01E02.mkv")}).json()
    client.put(f"/media/{second['media_id']}/position", json={"position_ms": 30_000})

    shown = client.get("/library", params={"path": str(season)}).json()
    assert [v["file"] for v in shown["videos"]] == ["S01E01.mkv", "S01E02.mkv", "S01E10.mkv"]
    assert [v["episode"] for v in shown["videos"]] == [1, 2, 10]
    assert [v["status"] for v in shown["videos"]] == ["watched", "progress", "new"]
    assert [v["has_subtitles"] for v in shown["videos"]] == [True, False, False]
    assert shown["parent"]["name"] == "Show"
    assert [(f["name"], f["count"]) for f in shown["siblings"]] == [("Season 1", 3), ("Season 2", 1)]
    assert shown["children"] == []
    assert shown["resume"]["path"] == str(season / "S01E02.mkv")

    assert client.get("/library").json()["path"] == str(season)


def test_library_missing_folder_is_404(client, tmp_path):
    assert client.get("/library", params={"path": str(tmp_path / "nope")}).status_code == 404
