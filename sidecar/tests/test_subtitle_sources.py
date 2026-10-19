import shutil
import subprocess
import threading
import time
from pathlib import Path

import pytest

from services.media import find_subtitle_tracks as subtitle_sources

needs_ffmpeg = pytest.mark.skipif(not shutil.which("ffmpeg"), reason="needs ffmpeg and ffprobe")


def load_until_ready(client, body: dict, timeout: float = 30) -> dict:
    """A load of an embedded track, asked again until the sidecar has read all of it."""
    deadline = time.monotonic() + timeout
    while True:
        answer = client.post("/subtitles/load", json=body).json()
        if answer["ready"] or time.monotonic() > deadline:
            return answer
        time.sleep(0.02)

VTT = "WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nHello from VTT\n"
ASS_EVENTS = "Dialogue: 0,0:00:00.50,0:00:01.50,Default,,0,0,0,,{\\i1}Embedded{\\i0} line\n"


def test_finds_files_next_to_video_and_flags_pictures(tmp_path):
    video = tmp_path / "Movie.mkv"
    video.touch()
    for name in ["Movie.srt", "Movie.en.vtt", "Movie.idx", "Movie.sub", "Other.srt", "Movie.txt"]:
        (tmp_path / name).touch()
    streams = [
        {"index": 0, "type": "video", "codec": "h264", "language": None, "title": None},
        {
            "index": 3, "type": "subtitle", "codec": "ass", "language": "eng", "title": "Full",
            "default": True, "forced": False, "hearing_impaired": True,
        },
        {
            "index": 4, "type": "subtitle", "codec": "hdmv_pgs_subtitle", "language": "eng", "title": None,
            "default": False, "forced": True, "hearing_impaired": False,
        },
    ]
    found = {(s["kind"], Path(s["locator"]).name): (s["lang"], s["image"]) for s in subtitle_sources(video, streams)}
    assert found == {
        ("external", "Movie.en.vtt"): ("en", False),
        ("external", "Movie.srt"): (None, False),
        ("external", "Movie.sub"): (None, True),  # VobSub, because Movie.idx is there
        ("embedded", "3"): ("eng", False),
        ("embedded", "4"): ("eng", True),  # PGS
    }
    english = next(s for s in subtitle_sources(video, streams) if s["locator"] == "3")
    assert (english["default"], english["forced"], english["hearing_impaired"]) == (True, False, True)


@needs_ffmpeg
def test_external_microdvd_uses_the_video_frame_rate(client, tmp_path):
    video = tmp_path / "Movie.mkv"
    subprocess.run(
        ["ffmpeg", "-v", "error", "-f", "lavfi", "-i", "color=c=black:s=64x64:r=25:d=2",
         "-c:v", "ffv1", str(video)],
        check=True,
    )
    (tmp_path / "Movie.sub").write_text("{0}{25}One second\\n")
    media = client.post("/media/open", json={"path": str(video)}).json()
    [source] = media["subtitle_sources"]

    answer = client.post("/subtitles/load", json={
        "media_id": media["media_id"],
        **{key: source[key] for key in ("kind", "locator", "codec", "lang")},
    }).json()

    assert [(cue["start_ms"], cue["end_ms"]) for cue in answer["cues"]] == [(0, 1000)]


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
    [cue] = load_until_ready(client, body)["cues"]
    assert (cue["start_ms"], cue["end_ms"], cue["text"]) == (500, 1500, "Embedded line")


def test_an_embedded_track_is_answered_as_it_is_read(client, tmp_path, monkeypatch):
    video = tmp_path / "film.mkv"
    video.write_bytes(b"x" * 100)
    media = client.post("/media/open", json={"path": str(video)}).json()
    # The reading itself is the windowed reader's job; here it is held open, so the answer before it ends
    # is the one a learner's first load gets.
    started, release = threading.Event(), threading.Event()

    def held(*args, **kwargs):
        kwargs["publish"]([], 0.1, 60_000)
        started.set()
        release.wait(10)
        return []

    monkeypatch.setattr("controllers.subtitle_controller.read_track", held)
    body = {"media_id": media["media_id"], "kind": "embedded", "locator": "2", "codec": "subrip",
            "lang": "eng"}

    client.post("/subtitles/load", json=body)

    assert started.wait(10), "the first load starts the read"
    first = client.post("/subtitles/load", json=body).json()
    assert (first["cues"], first["source_id"], first["ready"], first["read_through_ms"]) == (
        [], None, False, 60_000,
    )
    assert client.post("/subtitles/load", json=body).json()["ready"] is False

    release.set()
    done = load_until_ready(client, body)
    assert (done["source_id"], done["ready"]) != (None, False)
    stored = client.post("/subtitles/load", json=body).json()
    assert (stored["source_id"], stored["ready"]) == (done["source_id"], True)


def test_unknown_media_is_404(client):
    body = {"media_id": "nope", "kind": "embedded", "locator": "2", "codec": "ass"}
    assert client.post("/subtitles/load", json=body).status_code == 404
