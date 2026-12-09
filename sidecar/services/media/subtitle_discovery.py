"""Lists the subtitle tracks a video has: files next to it and tracks inside it."""

from pathlib import Path

# Subtitle codecs ffmpeg can turn into text. Anything else (PGS, VobSub, DVB) is a picture.
TEXT_SUBS = {"subrip", "ass", "ssa", "webvtt", "mov_text", "microdvd", "text", "subviewer", "realtext", "sami"}
SUB_EXTS = {".srt", ".vtt", ".ass", ".ssa", ".sub"}


def find_subtitle_tracks(video: Path, streams: list[dict], in_dir: list[Path] | None = None) -> list[dict]:
    """External files named after the video (Movie.srt, Movie.en.srt), then embedded subtitle streams.

    `in_dir` is the litter of the video's folder, read by the caller once for every
    video in it; without it the folder is listed here, for the one video at a time."""
    found = []
    for f in sorted(in_dir if in_dir is not None else video.parent.iterdir()):
        if f.suffix.lower() not in SUB_EXTS or not f.name.startswith(video.stem + "."):
            continue
        middle = f.name[len(video.stem) + 1 : -len(f.suffix)]  # "", "en", "en.forced"
        found.append({
            "kind": "external",
            "locator": str(f),
            "lang": middle.split(".")[0] or None,
            "codec": f.suffix[1:].lower(),
            "title": f.name,
            # A .sub next to a .idx is VobSub (pictures), not MicroDVD text.
            "image": f.suffix.lower() == ".sub" and f.with_suffix(".idx").exists(),
        })
    for s in streams:
        if s["type"] == "subtitle":
            found.append({
                "kind": "embedded",
                "locator": str(s["index"]),
                "lang": s["language"],
                "codec": s["codec"],
                "title": s["title"],
                "image": s["codec"] not in TEXT_SUBS,
                "default": s.get("default", False),
                "forced": s.get("forced", False),
                "hearing_impaired": s.get("hearing_impaired", False),
            })
    return found
