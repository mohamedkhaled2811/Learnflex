import pytest

from services.subtitles import embedded_track


def srt(start_ms: int, end_ms: int, text: str = "line") -> bytes:
    def stamp(ms: int) -> str:
        return f"{ms // 3600000:02d}:{ms // 60000 % 60:02d}:{ms // 1000 % 60:02d},{ms % 1000:03d}"
    return f"1\n{stamp(start_ms)} --> {stamp(end_ms)}\n{text}\n".encode()


def test_windows_open_short_and_grow():
    assert list(embedded_track.windows(25 * 60 * 1000))[:3] == [
        (0, embedded_track.FIRST_WINDOW_MS),
        (embedded_track.FIRST_WINDOW_MS, embedded_track.WINDOW_MS),
        (embedded_track.FIRST_WINDOW_MS + embedded_track.WINDOW_MS, embedded_track.WINDOW_MS),
    ]


def test_a_film_of_unknown_length_is_read_in_one_go():
    assert list(embedded_track.windows(None)) == [(0, None)]


def test_a_track_is_read_window_by_window_in_the_films_own_times(monkeypatch):
    calls, progress = [], []

    def fake_extract(video, index, codec, start_ms=0, duration_ms=None):
        calls.append((start_ms, duration_ms))
        return srt(start_ms + 4000, start_ms + 5000)

    monkeypatch.setattr(embedded_track, "extract_track", fake_extract)

    cues = embedded_track.read_track("film.mkv", 2, "subrip", 25 * 60 * 1000,
                                     publish=lambda read, share: progress.append((len(read), share)))

    assert [c["start_ms"] for c in cues][:2] == [4000, embedded_track.FIRST_WINDOW_MS + 4000]
    assert [c["index"] for c in cues] == list(range(len(cues))), "the quiz counts cues from the first one"
    assert all(duration is not None for _, duration in calls), "each window is bounded, so playback can start"
    assert progress[0][0] == 1, "the first window's cues are published before the next one is read"
    assert progress[-1][1] == pytest.approx(1.0)


def test_a_window_with_no_dialogue_in_it_is_not_a_failure(monkeypatch):
    def fake_extract(video, index, codec, start_ms=0, duration_ms=None):
        # A track of signs only can have nothing to say for the first stretch of the film.
        return b"" if start_ms == 0 else srt(start_ms + 4000, start_ms + 5000)

    monkeypatch.setattr(embedded_track, "extract_track", fake_extract)

    cues = embedded_track.read_track("film.mkv", 2, "subrip", 15 * 60 * 1000)

    assert [c["start_ms"] for c in cues][:2] == [embedded_track.FIRST_WINDOW_MS + 4000,
                                                 embedded_track.FIRST_WINDOW_MS + embedded_track.WINDOW_MS + 4000]


def test_a_cue_read_in_two_windows_is_kept_once(monkeypatch):
    def fake_extract(video, index, codec, start_ms=0, duration_ms=None):
        # The line just before the first window's end is read again at the start of the next window, which
        # begins where that window's overlap did.
        return srt(124000, 125000) if start_ms == 0 else srt(start_ms + 4000, start_ms + 5000)

    monkeypatch.setattr(embedded_track, "extract_track", fake_extract)

    cues = embedded_track.read_track("film.mkv", 2, "subrip", 15 * 60 * 1000)

    starts = [c["start_ms"] for c in cues]
    assert starts == sorted(set(starts))
    assert starts == [124000, 724000]
