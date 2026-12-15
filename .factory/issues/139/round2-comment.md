Correction round 2 — advance gate committed (`2b3d7e6`), pushed at `c1befff`.

What the recording showed: sequential hovers across different files; the bleed frames are frozen (previous file's last frame held in the shared native texture), matching "from where it stopped". Mic-audio STT was unavailable to the builders (shell allowlist denied ffmpeg/whisper), so findings rest on the frames + code trace — disclosed, not inferred silently.

Round-2 fix (ui): readiness now requires playback to advance past an earlier position at/beyond the switch target (anchor rule). Announcement-only signals (frames signal, load zero, start target, stale pre-seek position) no longer fade a snippet in. 3 new tests were red pre-fix, green now; independent verify PASS (743 tests, analyze clean). UX triage: 0 confirmed UX findings; scenario not run (no hover scenario exists).

Still open, honestly: the by-construction engine guarantee (presented-frame signal in vendored media_kit_video, request 005) is BLOCKED on operator action — `.opencode/agents/factory-ui.md` permissions need regeneration after the factory.yaml glob amendment (data layer proved no Dart-reachable signal exists; UI native phase permission-denied at the gate). Packet is trace-ready for immediate re-dispatch after regen; minor F1/F3 items bundle into that phase. Until then the advance gate is the sole protection.

Labels reset to `factory:needs-review` (correction push; CI queued on this head). PR body updated. Operator runtime sweep on this head still required before merge — items retained in the body.
