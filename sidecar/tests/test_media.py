import shutil
import subprocess

import pytest

from services.media import fingerprint as media_id, probe
from services.media.fingerprint import CHUNK


def test_same_content_same_id_under_any_name(tmp_path):
    a, b = tmp_path / "a.mkv", tmp_path / "b.mp4"
    a.write_bytes(b"movie" * 1000)
    b.write_bytes(b"movie" * 1000)
    assert media_id(a) == media_id(b)


def test_change_in_last_chunk_changes_id(tmp_path):
    f = tmp_path / "big.mkv"
    data = bytearray(3 * CHUNK)
    f.write_bytes(data)
    before = media_id(f)
    data[-1] = 1
    f.write_bytes(data)
    assert media_id(f) != before


def test_middle_of_large_file_is_not_read(tmp_path):
    # Only size + head + tail count; that is what keeps hashing a 50 GB file instant.
    f = tmp_path / "big.mkv"
    data = bytearray(3 * CHUNK)
    f.write_bytes(data)
    before = media_id(f)
    data[CHUNK + 10] = 1
    f.write_bytes(data)
    assert media_id(f) == before


needs_ffmpeg = pytest.mark.skipif(not shutil.which("ffmpeg"), reason="needs ffmpeg and ffprobe")


@needs_ffmpeg
def test_probe_lists_container_and_streams(tmp_path):
    f = tmp_path / "tone.mkv"
    subprocess.run(
        ["ffmpeg", "-v", "error", "-f", "lavfi", "-i", "sine=d=1", "-metadata:s:a:0", "language=ara", str(f)],
        check=True,
    )
    info = probe(f)
    assert info["container"] == "Matroska / WebM"
    assert {"type": "audio", "language": "ara", "channels": 1}.items() <= info["streams"][0].items()
    assert info["error"] is None


@needs_ffmpeg
def test_probe_reports_subtitle_dispositions(tmp_path):
    video = tmp_path / "film.mkv"
    subtitles = tmp_path / "film.srt"
    subtitles.write_text("1\n00:00:00,000 --> 00:00:01,000\nHello\n")
    subprocess.run(
        [
            "ffmpeg", "-v", "error", "-f", "lavfi", "-i", "color=d=1:s=64x64",
            "-i", str(subtitles), "-c:v", "ffv1", "-c:s", "srt",
            "-disposition:s:0", "default+forced+hearing_impaired", str(video),
        ],
        check=True,
    )

    [track] = [s for s in probe(video)["streams"] if s["type"] == "subtitle"]
    assert (track["default"], track["forced"], track["hearing_impaired"]) == (True, True, True)


@needs_ffmpeg
def test_probe_of_garbage_returns_error(tmp_path):
    f = tmp_path / "broken.mp4"
    f.write_bytes(b"\0" * 10_000)
    info = probe(f)
    assert info["streams"] == []
    assert info["error"]


@needs_ffmpeg
def test_probe_reads_a_file_whose_metadata_is_not_latin1(tmp_path):
    # ffprobe writes UTF-8; a text pipe on Windows is decoded as cp1252 unless told otherwise, and
    # the decode fails on the first Arabic byte. The read then comes back empty and silent: no
    # streams, no error — so a titled film lost its embedded subtitles and its rotation.
    f = tmp_path / "arabic.mkv"
    subprocess.run(
        ["ffmpeg", "-v", "error", "-f", "lavfi", "-i", "sine=d=1",
         "-metadata", "title=فيلم عربي", str(f)],
        check=True,
    )
    info = probe(f)
    assert info["streams"][0]["type"] == "audio"
    assert info["duration_s"] == pytest.approx(1.0, abs=0.2)
    assert info["error"] is None


@needs_ffmpeg
def test_probe_reports_clockwise_rotation_like_mpv(tmp_path):
    plain, phone = tmp_path / "plain.mov", tmp_path / "phone.mov"
    subprocess.run(["ffmpeg", "-v", "error", "-f", "lavfi", "-i", "testsrc2=d=1:s=64x32", str(plain)], check=True)
    # 90° counter-clockwise in the display matrix is shown by mpv turned 270° clockwise. ffmpeg 6+ writes it
    # with -display_rotation and ignores a "rotate" tag; ffmpeg 4 only has the tag.
    remux = ["ffmpeg", "-v", "error", "-display_rotation:v:0", "90", "-i", str(plain), "-c", "copy", str(phone)]
    if subprocess.run(remux).returncode != 0:
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(plain), "-c", "copy", "-metadata:s:v:0", "rotate=90",
                        str(phone)], check=True)
    assert probe(plain)["streams"][0]["rotate"] == 0
    assert probe(phone)["streams"][0]["rotate"] == 270
