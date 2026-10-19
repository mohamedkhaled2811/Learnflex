import shutil
import subprocess
import time
from pathlib import Path

import pytest

from services.subtitles import embedded_track, indexed_track
from services.subtitles.indexed_track import read_indexed_track
from services.subtitles.subtitle_parser import parse_subtitles

needs_ffmpeg = pytest.mark.skipif(not shutil.which("ffmpeg"), reason="needs ffmpeg and ffprobe")

SRT_ONE = "1\n00:00:01,500 --> 00:00:02,750\nFirst line\n\n2\n00:00:04,000 --> 00:00:05,000\nSecond line\n"
SRT_TWO = "1\n00:00:02,000 --> 00:00:03,000\nDeuxieme ligne\n"


def build_mkv(tmp_path: Path, *srts: str, seconds: int = 30) -> Path:
    """A tiny film with one SRT subtitle track per text, in the order given."""
    video = tmp_path / "film.mkv"
    command = ["ffmpeg", "-v", "error", "-f", "lavfi", "-i", f"color=d={seconds}:s=64x64"]
    for number, text in enumerate(srts):
        path = tmp_path / f"in{number}.srt"
        path.write_text(text)
        command += ["-i", str(path)]
    command += ["-map", "0", "-c:s", "srt"]
    for number in range(len(srts)):
        command += ["-map", str(number + 1), f"-metadata:s:s:{number}", "language=eng"]
    subprocess.run(command + [str(video)], check=True)
    return video


def cues_of(data: bytes) -> list[tuple]:
    return [(c["start_ms"], c["end_ms"], c["text"]) for c in parse_subtitles(data)]


def load_until_ready(client, body: dict, timeout: float = 10) -> dict:
    """A load of an embedded track, asked again until the sidecar has read all of it."""
    deadline = time.monotonic() + timeout
    while True:
        answer = client.post("/subtitles/load", json=body).json()
        if answer["ready"] or time.monotonic() > deadline:
            return answer
        time.sleep(0.02)


@needs_ffmpeg
def test_a_track_the_index_names_is_read_whole(tmp_path):
    video = build_mkv(tmp_path, SRT_ONE)
    data = read_indexed_track(video, 1, "subrip")
    assert data is not None
    assert cues_of(data) == [(1500, 2750, "First line"), (4000, 5000, "Second line")]


@needs_ffmpeg
def test_block_durations_use_the_segment_timestamp_scale(tmp_path):
    video = build_mkv(tmp_path, SRT_ONE)
    data = bytearray(video.read_bytes())
    scale_id = data.index(bytes((0x2A, 0xD7, 0xB1)))
    size = data[scale_id + 3] & 0x7f
    payload = scale_id + 4
    data[payload:payload + size] = (2_000_000).to_bytes(size, "big")
    video.write_bytes(data)

    data = read_indexed_track(video, 1, "subrip")

    assert data is not None
    assert cues_of(data)[0][:2] == (3000, 5500)


@needs_ffmpeg
def test_cues_without_indexed_durations_fall_back_to_ffmpeg(tmp_path, monkeypatch):
    video = build_mkv(tmp_path, SRT_ONE)
    read_entries = indexed_track._cue_entries
    read_block = indexed_track._block_in_window
    extracted = []

    def without_index_durations(f, at, size, track, scale):
        return [(*entry[:3], None) for entry in read_entries(f, at, size, track, scale)]

    def without_block_durations(data, track):
        block = read_block(data, track)
        return None if block is None else (block[0], None, block[2])

    def extract(video, index, codec, start_ms=0, duration_ms=None):
        extracted.append((start_ms, duration_ms))
        return SRT_ONE.encode()

    monkeypatch.setattr(indexed_track, "_cue_entries", without_index_durations)
    monkeypatch.setattr(indexed_track, "_block_in_window", without_block_durations)
    monkeypatch.setattr(embedded_track, "extract_track", extract)

    cues = embedded_track.read_track(video, 1, "subrip", 30_000)

    assert [(cue["start_ms"], cue["end_ms"], cue["text"]) for cue in cues] == [
        (1500, 2750, "First line"),
        (4000, 5000, "Second line"),
    ]
    assert extracted == [(0, 65_000)]


@needs_ffmpeg
def test_each_stream_gets_the_lines_of_its_own_track(tmp_path):
    video = build_mkv(tmp_path, SRT_ONE, SRT_TWO)
    first, second = read_indexed_track(video, 1, "subrip"), read_indexed_track(video, 2, "subrip")
    assert first is not None and second is not None
    assert [cue[2] for cue in cues_of(first)] == ["First line", "Second line"]
    assert [cue[2] for cue in cues_of(second)] == ["Deuxieme ligne"]


def test_a_file_the_index_cannot_reach_is_left_to_ffmpeg(tmp_path):
    video = tmp_path / "movie.mp4"
    video.write_bytes(b"\x00\x00\x00\x18ftypmp42")
    assert read_indexed_track(video, 1, "subrip") is None, "the file is not Matroska"
    assert read_indexed_track(tmp_path / "missing.mkv", 1, "subrip") is None, "there is no file"


@needs_ffmpeg
def test_streams_the_reader_does_not_serve_are_left_to_ffmpeg(tmp_path):
    video = build_mkv(tmp_path, SRT_ONE)
    assert read_indexed_track(video, 1, "ass") is None, "another codec's blocks are not SRT text"
    assert read_indexed_track(video, 0, "subrip") is None, "the video stream is not a subtitle track"
    assert read_indexed_track(video, 9, "subrip") is None, "there is no tenth stream"


def test_a_matroska_file_without_cues_falls_back_to_the_windowed_read(tmp_path, monkeypatch):
    # Matroska's smallest film: an EBML header and a segment holding one SRT subtitle track, and no index.
    entry = b"\xae\x92" + b"\xd7\x81\x01" + b"\x83\x81\x11" + b"\x86\x8a" + b"S_TEXT/UTF8"
    tracks = b"\x16\x54\xae\x6b\x94" + entry
    video = tmp_path / "film.mkv"
    video.write_bytes(b"\x1a\x45\xdf\xa3\x84\x00\x00\x00\x00" + b"\x18\x53\x80\x67\x99" + tracks)

    assert read_indexed_track(video, 0, "subrip") is None, "with no cue index the track cannot be read"

    def fake_extract(video, index, codec, start_ms=0, duration_ms=None):
        return b"1\n00:00:01,000 --> 00:00:02,000\nA line\n"

    monkeypatch.setattr(embedded_track, "extract_track", fake_extract)
    published = []
    cues = embedded_track.read_track(video, 0, "subrip", 30_000,
                                     publish=lambda read, share, through: published.append(share))

    assert [c["text"] for c in cues] == ["A line"], "the windowed read has it"
    assert published[-1] == pytest.approx(1.0)


@needs_ffmpeg
def test_read_track_reads_an_indexed_track_without_calling_ffmpeg(tmp_path, monkeypatch):
    video = build_mkv(tmp_path, SRT_ONE)

    def explode(*args, **kwargs):
        raise AssertionError("the windowed read is not needed for an indexed track")

    monkeypatch.setattr(embedded_track, "extract_track", explode)
    published = []
    cues = embedded_track.read_track(video, 1, "subrip", 30_000,
                                     publish=lambda read, share, through: published.append((len(read), share, through)))

    assert [(c["start_ms"], c["end_ms"], c["text"]) for c in cues] == [
        (1500, 2750, "First line"),
        (4000, 5000, "Second line"),
    ]
    assert published == [(2, 1.0, 30_000)], "an indexed track arrives whole, in one answer"


@needs_ffmpeg
def test_a_load_serves_an_indexed_track_without_ffmpeg(client, tmp_path, monkeypatch):
    video = build_mkv(tmp_path, SRT_ONE)

    def explode(*args, **kwargs):
        raise AssertionError("the windowed read is not needed for an indexed track")

    monkeypatch.setattr(embedded_track, "extract_track", explode)
    media = client.post("/media/open", json={"path": str(video)}).json()
    [source] = media["subtitle_sources"]
    assert source["kind"] == "embedded"
    body = {"media_id": media["media_id"], **{k: source[k] for k in ("kind", "locator", "codec", "lang")}}

    answer = load_until_ready(client, body)

    assert [c["text"] for c in answer["cues"]] == ["First line", "Second line"]
