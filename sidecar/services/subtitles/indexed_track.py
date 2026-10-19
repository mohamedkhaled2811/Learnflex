"""An embedded text track read through the file's own index, in one call.

ffmpeg has to demux a file from the start to reach a track inside it, which on a large film on a hard disk
takes minutes. Matroska carries a `Cues` index that names, for every subtitle cue, the block's cluster and
its offset inside that cluster, so a block can be read by seeking straight to it. Anything the index cannot
serve — a file that is not Matroska, a codec whose blocks are not plain SRT text, a track the file has no
cues for — answers None, and the caller reads the film a window at a time instead.

The `index` is ffmpeg's stream index: for Matroska that is the position of the track's entry in `Tracks`,
which is the order the `Cues` entries and `ffprobe` agree on.
"""

from pathlib import Path

EBML = 0x1A45DFA3
SEGMENT = 0x18538067
INFO = 0x1549A966
TIMESTAMP_SCALE = 0x2AD7B1
SEEK_HEAD = 0x114D9B74
TRACKS = 0x1654AE6B
CUES = 0x1C53BB6B
CLUSTER = 0x1F43B675
SEEK = 0x4DBB
SEEK_ID = 0x53AB
SEEK_POSITION = 0x53AC
TRACK_ENTRY = 0xAE
TRACK_NUMBER = 0xD7
TRACK_TYPE = 0x83
CODEC_ID = 0x86
CONTENT_ENCODINGS = 0x6D80
CUE_POINT = 0xBB
CUE_TIME = 0xB3
CUE_DURATION = 0xB2
CUE_TRACK_POSITIONS = 0xB7
CUE_TRACK = 0xF7
CUE_CLUSTER_POSITION = 0xF1
CUE_RELATIVE_POSITION = 0xF0
BLOCK_GROUP = 0xA0
BLOCK = 0xA1
SIMPLE_BLOCK = 0xA3
BLOCK_DURATION = 0x9B

SRT_CODEC = "subrip"  # ffprobe's name for Matroska's S_TEXT/UTF8, raw SRT text in plain blocks
CODEC_NAME = "S_TEXT/UTF8"
SUBTITLE_TRACK = 17  # Matroska's track type for subtitles
NANOSECONDS_PER_MILLISECOND = 1_000_000
DEFAULT_SCALE = NANOSECONDS_PER_MILLISECOND

BLOCK_WINDOW = 4096  # bytes read around one block: its headers sit just before it, its text right inside
PAD = 16  # the block sits up to twelve bytes after the cue's relative position; keep its header in view
TAIL = 16 * 1024 * 1024  # bytes at the end of the file searched for Cues when no SeekHead names it
LACING = 0x06  # block flags' lacing bits: a laced block is not a shape this reader serves


class _Unusable(Exception):
    """The file's index cannot serve this track."""


def read_indexed_track(video: Path, index: int, codec: str) -> bytes | None:
    """The whole track as SRT bytes, or None when the index cannot serve it."""
    if codec != SRT_CODEC:
        return None
    try:
        with open(video, "rb") as f:
            seg_data, seg_size = _segment(f)
            elements = _until_first_cluster(f, seg_data, seg_size)
            tracks_at = elements.get(TRACKS)
            if tracks_at is None:
                raise _Unusable("no track list")
            track = _track(f, *tracks_at, index)
            cues_at = elements.get(CUES) or _cues_in_seek_head(f, elements.get(SEEK_HEAD), seg_data) or _cues_in_tail(f)
            if cues_at is None:
                raise _Unusable("no cue index")
            scale = _scale(f, elements.get(INFO))
            entries = _cue_entries(f, *cues_at, track, scale)
            if not entries:
                raise _Unusable("no cues for this track")
            return _srt(_read_blocks(f, seg_data, entries, track, scale))
    except (_Unusable, ValueError, EOFError, IndexError, OSError):
        return None


def _vint(f, marker: bool) -> tuple[int, int]:
    """One variable-length integer read from the file, and the bytes it took."""
    b0 = f.read(1)
    if not b0:
        raise EOFError
    b0 = b0[0]
    length = 1
    mask = 0x80
    while not (b0 & mask):
        length += 1
        mask >>= 1
        if length > 8:
            raise ValueError("bad variable-length integer")
    value = b0 if marker else b0 & (0xFF >> length)
    rest = f.read(length - 1)
    if len(rest) != length - 1:
        raise EOFError
    for b in rest:
        value = (value << 8) | b
    return value, length


def _element(f) -> tuple[int, int, int]:
    """(id, size, header bytes) of the element at the cursor, which ends at its data."""
    eid, ilen = _vint(f, marker=True)
    size, slen = _vint(f, marker=False)
    if size == (1 << (7 * slen)) - 1:
        raise _Unusable("element of unknown size")
    return eid, size, ilen + slen


def _bytes_vint(buf: bytes, at: int, marker: bool) -> tuple[int, int]:
    b0 = buf[at]
    if b0 == 0:
        raise ValueError("bad variable-length integer")
    length = 1
    mask = 0x80
    while not (b0 & mask):
        length += 1
        mask >>= 1
        if length > 8:
            raise ValueError("bad variable-length integer")
    if at + length > len(buf):
        raise IndexError("variable-length integer past the window")
    value = b0 if marker else b0 & (0xFF >> length)
    for i in range(1, length):
        value = (value << 8) | buf[at + i]
    return value, length


def _element_bytes(buf: bytes, at: int) -> tuple[int, int, int]:
    eid, ilen = _bytes_vint(buf, at, marker=True)
    size, slen = _bytes_vint(buf, at + ilen, marker=False)
    return eid, size, ilen + slen


def _uint(f, at: int, size: int) -> int:
    f.seek(at)
    return int.from_bytes(f.read(size), "big")


def _segment(f) -> tuple[int, int]:
    """(where the segment's data starts, its length)."""
    eid, size, _ = _element(f)
    if eid != EBML:
        raise _Unusable("not an EBML file")
    f.seek(size, 1)
    eid, size, _ = _element(f)
    if eid != SEGMENT:
        raise _Unusable("no segment")
    return f.tell(), size


def _children(f, at: int, size: int) -> list[tuple[int, int, int]]:
    """(id, data position, data size) of each element inside [at, at + size)."""
    out = []
    f.seek(at)
    end = at + size
    while f.tell() < end:
        eid, esize, _ = _element(f)
        out.append((eid, f.tell(), esize))
        f.seek(esize, 1)
    return out


def _until_first_cluster(f, seg_data: int, seg_size: int) -> dict[int, tuple[int, int]]:
    """Position and size of the elements wanted before the first cluster, by id."""
    wanted = (INFO, SEEK_HEAD, TRACKS, CUES)
    found: dict[int, tuple[int, int]] = {}
    f.seek(seg_data)
    end = seg_data + seg_size
    while f.tell() < end:
        eid, size, _ = _element(f)
        if eid in wanted:
            found[eid] = (f.tell(), size)
        elif eid == CLUSTER:
            break
        f.seek(size, 1)
    return found


def _track(f, at: int, size: int, index: int) -> int:
    """The track number of the ffmpeg stream at `index`, which counts every track in entry order."""
    entries = [(a, s) for eid, a, s in _children(f, at, size) if eid == TRACK_ENTRY]
    if not 0 <= index < len(entries):
        raise _Unusable("stream index out of range")
    number = _track_number(f, *entries[index])
    if number is None:
        raise _Unusable("track is not plain SRT subtitles")
    return number


def _track_number(f, at: int, size: int) -> int | None:
    """The entry's track number when it is plain SRT subtitles, None when it is anything else."""
    number = type_ = codec = None
    compressed = False
    for eid, qat, qsize in _children(f, at, size):
        if eid == TRACK_NUMBER:
            number = _uint(f, qat, qsize)
        elif eid == TRACK_TYPE:
            type_ = _uint(f, qat, qsize)
        elif eid == CODEC_ID:
            f.seek(qat)
            codec = f.read(qsize).decode("ascii", "replace")
        elif eid == CONTENT_ENCODINGS:
            compressed = True
    if type_ != SUBTITLE_TRACK or codec != CODEC_NAME or compressed:
        return None
    return number


def _scale(f, info: tuple[int, int] | None) -> int:
    """The nanoseconds one timestamp tick stands for."""
    if info is None:
        return DEFAULT_SCALE
    for eid, at, size in _children(f, *info):
        if eid == TIMESTAMP_SCALE:
            return _uint(f, at, size)
    return DEFAULT_SCALE


def _cues_in_seek_head(f, head: tuple[int, int] | None, seg_data: int) -> tuple[int, int] | None:
    """Where the Cues element is, when a SeekHead entry says it: segment-relative position made absolute."""
    if head is None:
        return None
    for eid, at, size in _children(f, *head):
        if eid != SEEK:
            continue
        target = position = None
        for qid, qat, qsize in _children(f, at, size):
            if qid == SEEK_ID:
                target = _uint(f, qat, qsize)
            elif qid == SEEK_POSITION:
                position = _uint(f, qat, qsize)
        if target == CUES and position is not None:
            f.seek(seg_data + position)
            eid, csize, _ = _element(f)
            if eid == CUES:
                return f.tell(), csize
    return None


def _cues_in_tail(f) -> tuple[int, int] | None:
    """The Cues element found by scanning the end of the file."""
    f.seek(0, 2)
    file_size = f.tell()
    start = max(0, file_size - TAIL)
    f.seek(start)
    buf = f.read(file_size - start)
    at = len(buf)
    while True:
        at = buf.rfind(b"\x1c\x53\xbb\x6b", 0, at)
        if at < 0:
            return None
        try:
            eid, csize, hlen = _element_bytes(buf, at)
        except (ValueError, IndexError):
            continue
        if eid == CUES and start + at + hlen + csize <= file_size:
            return start + at + hlen, csize


def _cue_entries(f, at: int, size: int, track: int, scale: int) -> list[tuple[int, int, int, int | None]]:
    """(start ms, cluster, relative position, duration ms or None) of each cue of one track."""
    entries = []
    for eid, pat, psize in _children(f, at, size):
        if eid != CUE_POINT:
            continue
        children = _children(f, pat, psize)
        ticks = None
        for qid, qat, qsize in children:
            if qid == CUE_TIME:
                ticks = _uint(f, qat, qsize)
        for qid, qat, qsize in children:
            if qid != CUE_TRACK_POSITIONS:
                continue
            number = cluster = rel = duration = None
            for rid, rat, rsize in _children(f, qat, qsize):
                if rid == CUE_TRACK:
                    number = _uint(f, rat, rsize)
                elif rid == CUE_CLUSTER_POSITION:
                    cluster = _uint(f, rat, rsize)
                elif rid == CUE_RELATIVE_POSITION:
                    rel = _uint(f, rat, rsize)
                elif rid == CUE_DURATION:
                    duration = _uint(f, rat, rsize)
            if number != track:
                continue
            if ticks is None or cluster is None or rel is None:
                raise _Unusable("a cue without a reachable block")
            start = ticks * scale // NANOSECONDS_PER_MILLISECOND
            entries.append((start, cluster, rel, None if duration is None else
                            duration * scale // NANOSECONDS_PER_MILLISECOND))
    return entries


def _read_blocks(f, seg_data: int, entries: list, track: int, scale: int) -> list[tuple[int, int | None, bytes]]:
    """(start ms, duration ms or None, text) read block by block, straight from each cue's position."""
    rows = []
    for start, cluster, rel, cue_duration in entries:
        at = seg_data + cluster + rel - PAD
        if at < 0:
            raise _Unusable("block before the segment")
        f.seek(at)
        found = _block_in_window(f.read(BLOCK_WINDOW), track)
        if found is None:
            raise _Unusable("block not found")
        _, duration_ticks, text = found
        duration_ms = (None if duration_ticks is None else
                       duration_ticks * scale // NANOSECONDS_PER_MILLISECOND)
        rows.append((start, duration_ms if duration_ms is not None else cue_duration, text))
    return rows


def _block_in_window(buf: bytes, track: int) -> tuple[int, int | None, bytes] | None:
    """(relative timestamp, duration ticks, text) of the block of `track` in the window, or None.

    The block starts three to ten bytes after the cue's relative position — or right at it, when a muxer
    counts that position from the cluster's data — so every offset the two readings allow is tried.
    """
    for at in range(PAD, PAD + 17):
        try:
            eid, size, hlen = _element_bytes(buf, at)
        except (ValueError, IndexError):
            continue
        if eid not in (BLOCK_GROUP, SIMPLE_BLOCK):
            continue
        group = eid == BLOCK_GROUP
        if group:
            try:
                bid, bsize, bhlen = _element_bytes(buf, at + hlen)
            except (ValueError, IndexError):
                continue
            if bid != BLOCK:
                continue
            block_at, block_size = at + hlen + bhlen, bsize
        else:
            block_at, block_size = at + hlen, size
        try:
            number, nlen = _bytes_vint(buf, block_at, marker=False)
        except (ValueError, IndexError):
            continue
        if number != track:
            continue
        time_at = block_at + nlen
        if time_at + 3 > len(buf):
            continue
        rel_time = int.from_bytes(buf[time_at:time_at + 2], "big", signed=True)
        flags_at = time_at + 2
        text_at = flags_at + 1
        if text_at > block_at + block_size or block_at + block_size > len(buf):
            continue
        if buf[flags_at] & LACING:
            continue
        duration = None
        if group:
            q = block_at + block_size
            while q < at + hlen + size:
                try:
                    qid, qsize, qhlen = _element_bytes(buf, q)
                except (ValueError, IndexError):
                    break
                if qid == BLOCK_DURATION:
                    duration = int.from_bytes(buf[q + qhlen:q + qhlen + qsize], "big")
                q += qhlen + qsize
        return rel_time, duration, buf[text_at:block_at + block_size]
    return None


def _srt(rows: list[tuple[int, int | None, bytes]]) -> bytes:
    out = b""
    for number, (start, duration, text) in enumerate(rows, 1):
        text = text.replace(b"\r\n", b"\n").replace(b"\r", b"\n").strip(b"\n")
        out += b"%d\n%s --> %s\n%s\n\n" % (number, _stamp(start), _stamp(start + (duration or 0)), text)
    return out


def _stamp(ms: int) -> bytes:
    hours, rest = divmod(ms, 3_600_000)
    minutes, rest = divmod(rest, 60_000)
    seconds, millis = divmod(rest, 1000)
    return b"%02d:%02d:%02d,%03d" % (hours, minutes, seconds, millis)
