from media import CHUNK, media_id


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
