#!/usr/bin/env bash
# Builds the playback test matrix (SPEC › Acceptance test matrix) into test-media/.
# Needs an ffmpeg with libx264, libx265, libxvid, libmp3lame, libaom, libvpx and libopus.
# The PGS track of row 1 can't be made with ffmpeg (no PGS encoder); use a real Blu-ray rip for it.
set -euo pipefail
cd "$(dirname "$0")/../test-media"
ff() { ffmpeg -v error -y "$@"; }
SRC="testsrc2=s=1280x720:r=24"

# 1. MKV, HEVC 10-bit HDR10 (4K), DTS, two audio tracks, ASS subtitles
cat > row1.ass <<'EOF'
[Script Info]
ScriptType: v4.00+

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Default,Arial,20,&H00FFFFFF,&H000000FF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,2,2,2,10,10,10,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:01.00,0:00:04.00,Default,,0,0,0,,{\an8}{\i1}Keep your voice down.{\i0}
Dialogue: 0,0:00:05.00,0:00:09.00,Default,,0,0,0,,We're running out of time,\Nso make up your mind.
EOF
ff -f lavfi -i "testsrc2=s=3840x2160:r=24:d=10" \
   -f lavfi -i "sine=f=440:d=10" -f lavfi -i "sine=f=660:d=10" -i row1.ass \
   -map 0 -map 1 -map 2 -map 3 \
   -c:v libx265 -preset ultrafast -pix_fmt yuv420p10le \
   -x265-params "colorprim=bt2020:transfer=smpte2084:colormatrix=bt2020nc:hdr10=1:log-level=error" \
   -c:a dca -strict -2 -ac 2 -c:s ass \
   -metadata:s:a:0 language=eng -metadata:s:a:1 language=fre -metadata:s:s:0 language=eng \
   row1_hevc10_hdr_dts.mkv
rm row1.ass

# 2. MP4, H.264, AAC, no subtitles
ff -f lavfi -i "$SRC:d=10" -f lavfi -i "sine=f=330:d=10" -c:v libx264 -pix_fmt yuv420p -c:a aac row2_h264_aac.mp4

# 3. AVI, Xvid, MP3
ff -f lavfi -i "$SRC:d=10" -f lavfi -i "sine=f=330:d=10" -c:v libxvid -q:v 4 -c:a libmp3lame row3_xvid_mp3.avi

# 4. WebM, VP9, Opus, external .vtt
ff -f lavfi -i "$SRC:d=10" -f lavfi -i "sine=f=330:d=10" -c:v libvpx-vp9 -b:v 500k -deadline realtime -c:a libopus row4_vp9_opus.webm
printf 'WEBVTT\n\n00:00:01.000 --> 00:00:04.000\nThe <b>VTT</b> file sits next to the video.\n\n00:00:05.000 --> 00:00:08.000\nSecond line &amp; still synced.\n' > row4_vp9_opus.vtt

# 5. MKV, AV1, Opus
ff -f lavfi -i "$SRC:d=10" -f lavfi -i "sine=f=330:d=10" -c:v libaom-av1 -cpu-used 8 -crf 40 -row-mt 1 -c:a libopus row5_av1_opus.mkv

# 6. MPEG-TS, MPEG-2, AC-3
ff -f lavfi -i "$SRC:d=10" -f lavfi -i "sine=f=330:d=10" -c:v mpeg2video -q:v 4 -c:a ac3 row6_mpeg2_ac3.ts

# 7. MOV from a phone: HEVC with rotation metadata (stored landscape, shown portrait)
# (ffmpeg 4.x only writes the rotation matrix when remuxing, hence two steps.)
ff -f lavfi -i "$SRC:d=10" -f lavfi -i "sine=f=330:d=10" -c:v libx265 -preset ultrafast -tag:v hvc1 \
   -x265-params log-level=error -c:a aac row7.tmp.mov
ff -i row7.tmp.mov -c copy -metadata:s:v:0 rotate=90 row7_phone_hevc_rotate.mov
rm row7.tmp.mov

# 8. SRT in Windows-1256 (Arabic) next to a video
ff -f lavfi -i "$SRC:d=10" -f lavfi -i "sine=f=330:d=10" -c:v libx264 -pix_fmt yuv420p -c:a aac row8_cp1256.mp4
printf '1\n00:00:01,000 --> 00:00:04,000\nمرحبا، كيف حالك اليوم؟\n\n2\n00:00:05,000 --> 00:00:08,000\nهل تريد أن نذهب إلى السينما؟\n' | iconv -f utf-8 -t cp1256 > row8_cp1256.srt

# Speech for speech recognition (P2-8): JFK's 11 s inaugural excerpt (public domain), from faster-whisper's test data.
curl -sSfL -o jfk.flac https://github.com/SYSTRAN/faster-whisper/raw/master/tests/data/jfk.flac
ff -f lavfi -i "testsrc2=s=640x360:r=24" -i jfk.flac -shortest -c:v libx264 -pix_fmt yuv420p -c:a aac speech_jfk.mp4
rm jfk.flac

ls -la row* speech*
