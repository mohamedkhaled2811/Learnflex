import os
import subprocess
from pathlib import Path

from services.media import thumbnail as stills


def fake_ffmpeg(monkeypatch, fail=False):
    """ffmpeg on this machine, writing `jpeg` where it was told to, or
    failing the way it does on a file it cannot read."""
    calls = []

    def run(args, **kwargs):
        calls.append(args)
        if not fail:
            Path(args[-1]).write_bytes(b"jpeg")
        return subprocess.CompletedProcess(args, 1 if fail else 0)

    monkeypatch.setattr(stills.shutil, "which", lambda exe: "/ffmpeg")
    monkeypatch.setattr(stills.subprocess, "run", run)
    return calls


def test_a_still_is_taken_a_tenth_of_the_way_in(tmp_path, monkeypatch):
    calls = fake_ffmpeg(monkeypatch)
    video = tmp_path / "film.mkv"
    video.write_bytes(b"film")

    still = stills.capture_thumbnail(video, tmp_path / "thumbs", 600.0)

    assert still == stills.thumbnail_path(video, tmp_path / "thumbs")
    assert still.read_bytes() == b"jpeg"
    assert calls[0][calls[0].index("-ss") + 1] == "60.000"


def test_a_still_already_there_is_kept_until_the_file_changes(tmp_path, monkeypatch):
    calls = fake_ffmpeg(monkeypatch)
    video = tmp_path / "film.mkv"
    video.write_bytes(b"film")
    folder = tmp_path / "thumbs"

    stills.capture_thumbnail(video, folder, 600.0)
    stills.capture_thumbnail(video, folder, 600.0)
    assert len(calls) == 1

    video.write_bytes(b"film, replaced")
    stamp = video.stat()
    os.utime(video, (stamp.st_atime, stamp.st_mtime + 5))
    stills.capture_thumbnail(video, folder, 600.0)
    assert len(calls) == 2


def test_no_ffmpeg_and_a_failed_take_answer_none(tmp_path, monkeypatch):
    video = tmp_path / "film.mkv"
    video.write_bytes(b"film")

    monkeypatch.setattr(stills.shutil, "which", lambda exe: None)
    assert stills.capture_thumbnail(video, tmp_path / "thumbs", 600.0) is None

    fake_ffmpeg(monkeypatch, fail=True)
    assert stills.capture_thumbnail(video, tmp_path / "thumbs", 600.0) is None
