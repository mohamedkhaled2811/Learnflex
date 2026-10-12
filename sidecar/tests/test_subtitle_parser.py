from services.subtitles import blank_non_dialogue, parse_subtitles as parse

SRT = """\
2
00:00:05,000 --> 00:00:07,000
<i>I can't believe</i> you
<b>pulled it off.</b>

1
00:00:01,000 --> 00:00:02,500
{\\an8}Hello   there.

3
00:00:08,000 --> 00:00:09,000
<i> </i>
"""


def test_srt_strips_tags_sorts_and_numbers():
    cues = parse(SRT.encode())
    assert [(c["index"], c["start_ms"], c["end_ms"], c["text"]) for c in cues] == [
        (0, 1000, 2500, "Hello there."),
        (1, 5000, 7000, "I can't believe you\npulled it off."),
    ]
    assert "{\\i1}" in cues[1]["raw_text"]  # formatting kept in raw_text


def test_vtt_drops_voice_and_class_tags_and_entities():
    vtt = (
        "WEBVTT\n\nNOTE a comment\n\n"
        "00:00:01.000 --> 00:00:02.000 align:start\n<v Bob>Hi <c.yellow>you</c> &amp; me</v>\n"
    )
    [cue] = parse(vtt.encode())
    assert (cue["start_ms"], cue["text"]) == (1000, "Hi you & me")


def test_ass_skips_comments_and_drawings():
    ass = """\
[Script Info]
ScriptType: v4.00+

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Default,Arial,20,&H00FFFFFF,&H000000FF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,2,2,2,10,10,10,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:01.00,0:00:03.00,Default,,0,0,0,,{\\i1}Where{\\i0} are\\Nyou going?
Comment: 0,0:00:02.00,0:00:03.00,Default,,0,0,0,,translator note
Dialogue: 0,0:00:04.00,0:00:05.00,Default,,0,0,0,,{\\p1}m 0 0 l 100 0 100 100{\\p0}
"""
    [cue] = parse(ass.encode())
    assert (cue["start_ms"], cue["end_ms"], cue["text"]) == (1000, 3000, "Where are\nyou going?")


def test_microdvd_uses_fps():
    [cue] = parse(b"{25}{50}Hello|World\n", fps=25)
    assert (cue["start_ms"], cue["end_ms"], cue["text"]) == (1000, 2000, "Hello\nWorld")


def test_srt_in_windows_1256_arabic():
    lines = ["مرحبا، كيف حالك اليوم؟", "أنا بخير، شكرا لك.", "هل تريد أن نذهب إلى السينما؟"]
    srt = "".join(f"{i}\n00:00:0{i},000 --> 00:00:0{i},900\n{t}\n\n" for i, t in enumerate(lines, 1))
    cues = parse(srt.encode("cp1256"))
    assert [c["text"] for c in cues] == lines


def test_utf8_bom():
    [cue] = parse("﻿1\n00:00:01,000 --> 00:00:02,000\nCafé\n".encode())
    assert cue["text"] == "Café"


def dialogue(text: str) -> str:
    blanked = blank_non_dialogue(text)
    assert len(blanked) == len(text)  # offsets still match the cue text
    return " ".join(blanked.split())


def test_non_dialogue_is_blanked_sounds_songs_and_speakers():
    assert dialogue("[door slams]\nJOHN: Get out!") == "Get out!"
    assert dialogue("♪ Fly me to the moon ♪") == ""
    assert dialogue("- MARY: (laughs) You wish.\n- I do.") == "You wish. - I do."
    assert dialogue("It's 5:30 already.") == "It's 5:30 already."
