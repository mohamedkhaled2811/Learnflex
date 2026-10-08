import shutil
import subprocess

import pytest
from fastapi.testclient import TestClient

from db import migrate
from main import create_app
from media import subtitle_sources

needs_ffmpeg = pytest.mark.skipif(not shutil.which("ffmpeg"), reason="needs ffmpeg and ffprobe")

VTT = "WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nHello from VTT\n"
ASS_EVENTS = "Dialogue: 0,0:00:00.50,0:00:01.50,Default,,0,0,0,,{\\i1}Embedded{\\i0} line\n"


@pytest.fixture
def client(tmp_path):
    db = tmp_path / "learnflex.sqlite"
    migrate(db)
    return TestClient(create_app("t", db), headers={"Authorization": "Bearer t"})


def test_finds_files_next_to_video_and_flags_pictures(tmp_path):
    video = tmp_path / "Movie.mkv"
    video.touch()
    for name in ["Movie.srt", "Movie.en.vtt", "Movie.idx", "Movie.sub", "Other.srt", "Movie.txt"]:
        (tmp_path / name).touch()
    streams = [
        {"index": 0, "type": "video", "codec": "h264", "language": None, "title": None},
        {"index": 3, "type": "subtitle", "codec": "ass", "language": "eng", "title": "Full"},
        {"index": 4, "type": "subtitle", "codec": "hdmv_pgs_subtitle", "language": "eng", "title": None},
    ]
    found = {(s["kind"], s["locator"].split("/")[-1]): (s["lang"], s["image"]) for s in subtitle_sources(video, streams)}
    assert found == {
        ("external", "Movie.en.vtt"): ("en", False),
        ("external", "Movie.srt"): (None, False),
        ("external", "Movie.sub"): (None, True),  # VobSub, because Movie.idx is there
        ("embedded", "3"): ("eng", False),
        ("embedded", "4"): ("eng", True),  # PGS
    }


def test_loads_external_vtt_and_reuses_stored_cues(client, tmp_path):
    video = tmp_path / "Movie.webm"
    video.write_bytes(b"not really a video")
    (tmp_path / "Movie.vtt").write_text(VTT)
    media = client.post("/media/open", json={"path": str(video)}).json()
    [source] = media["subtitle_sources"]
    body = {"media_id": media["media_id"], **{k: source[k] for k in ("kind", "locator", "codec", "lang")}}

    first = client.post("/subtitles/load", json=body).json()
    assert [c["text"] for c in first["cues"]] == ["Hello from VTT"]
    again = client.post("/subtitles/load", json=body).json()
    assert again == first

    (tmp_path / "Movie.vtt").write_text(VTT.replace("Hello", "Changed"))
    changed = client.post("/subtitles/load", json=body).json()
    assert changed["source_id"] != first["source_id"]
    assert changed["cues"][0]["text"] == "Changed from VTT"


@needs_ffmpeg
def test_extracts_and_parses_embedded_ass(client, tmp_path):
    ass = tmp_path / "in.ass"
    ass.write_text(
        "[Script Info]\nScriptType: v4.00+\n\n[V4+ Styles]\n"
        "Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, "
        "Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, "
        "MarginV, Encoding\nStyle: Default,Arial,20,&H00FFFFFF,&H000000FF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,2,2,2,"
        "10,10,10,1\n\n[Events]\nFormat: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\n" + ASS_EVENTS
    )
    video = tmp_path / "film.mkv"
    subprocess.run(
        ["ffmpeg", "-v", "error", "-f", "lavfi", "-i", "color=d=2:s=64x64", "-i", str(ass),
         "-map", "0", "-map", "1", "-c:s", "ass", "-metadata:s:s:0", "language=eng", str(video)],
        check=True,
    )
    media = client.post("/media/open", json={"path": str(video)}).json()
    [source] = media["subtitle_sources"]
    assert (source["kind"], source["codec"], source["lang"], source["image"]) == ("embedded", "ass", "eng", False)
    body = {"media_id": media["media_id"], **{k: source[k] for k in ("kind", "locator", "codec", "lang")}}
    [cue] = client.post("/subtitles/load", json=body).json()["cues"]
    assert (cue["start_ms"], cue["end_ms"], cue["text"]) == (500, 1500, "Embedded line")


def test_unknown_media_is_404(client):
    body = {"media_id": "nope", "kind": "embedded", "locator": "2", "codec": "ass"}
    assert client.post("/subtitles/load", json=body).status_code == 404
