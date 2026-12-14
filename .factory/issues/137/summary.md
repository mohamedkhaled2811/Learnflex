# Issue #137 summary — Header chrome follows auto-hide

## What shipped
Player header row (back, vocabulary toggle, title + subtitle-status line) and the subtitle selection action bar now hide/reveal with controls and feed on the existing single-source auto-hide condition (`ControlsState.visible`): playing + inactivity hides all chrome; mouse move / any key reveals; pause pins visible. Wrap-only change in `player_screen.dart` (two `Visibility(maintainState: true)` wrappers) — visible-state geometry byte-identical, subtitles (lesson content) untouched and always rendered. Selection flow safe: picking pauses playback first, which pins chrome visible while selecting.

## Commits
- `770f96f` hide header with controls on auto-hide (rebased onto current main at publication)

## Verification
Read-only verify PASS: analyze clean, full suite 731 (725 base + 6 new coupled-visibility tests, red 6/6 on base by construction). 800×600 shown/hidden/rewoken overflow-free (committed test). No golden pair: repo has no player golden harness and at-rest pixels are unchanged (wrap-only); hidden state is proven by the behavior harness (offstage ⇒ not painted).

## Residuals
- Pre-existing selection-bar overflow ~204px at 800×600 with panel open (besidePanel leaves 284px for a ~480px fixed row) — reproduced on base, owned by #135 small-window hunt.
- Pre-existing 640×480 control-bar overflow — #135.
- Ask-box focus drop on hide (from #134) remains as previously recorded.
