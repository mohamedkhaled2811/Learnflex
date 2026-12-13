# Issue #123 — summary

Whole-repo sweep removing over-fitted UI tests per the operator testing doctrine.

## Result

- Suite: 689 → **675 tests, all passing** (−14: 5 whole-file + 9 D-only tests;
  ~25 additional over-fitted assertions stripped inside kept tests).
- `flutter analyze` clean. Verify PASS after one micro-correction
  (leftover `AnimatedOpacity` opacity assert in hover test removed).
- Stacked on #116 (PR #120): rebase onto main after #120 merges.

## Removed

- Whole files: `focus_indicator_test.dart` (border style only),
  `theme_manager_test.dart` (ThemeData style fields only).
- D-only tests: subtitle_overlay border-outline test; deck_and_transcription
  provider-in-tree group (4); pre_watch DropdownButton-absence test; hero
  "falls back to nothing" byKey test; design_lab backdrop-color scan test;
  provider_dialog local-notice byType test.
- D assertions inside kept behavior tests: LinearProgressIndicator
  presence/value (pre_watch, word_card_view), descendant card-structure
  (library_screen), AnimatedOpacity values + byType screen presence +
  geometry tap (hero), ChoiceChip.selected prop + duplicate counts
  (settings_widgets), ancestor onPressed reads (word_card, profile_picker,
  provider_dialog), ReviewScreen prop read (routes_manager), #116 duration
  position/quadrant/ancestor + play-disc/dim/cursor structure asserts.

## Kept (by doctrine)

Logic (~517 tests), copy-function tests, source-scan guards (architecture,
design tokens, ARB parity, input/paths), behavior contracts (semantics
names/flags/slider, key→sidecar calls, clipboard, dialog results, duration
TEXT presence, splitter and hover state-machine tests). Borderline-kept with
recorded reasons: routes_manager byType screen presence (navigation outcome
proxy), hero tapAt coordinates (stimulus location is the behavior there),
design_lab tap→accent state assert.

## Notes

- Two files sat outside the ui agent's edit globs (root-level widget tests);
  resolved via orchestrator escape hatch (signed), and the adapter preset now
  owns them explicitly for future branches.
- One production comment fix: thumbBadge doc no longer mentions hover play.
- No visual/behavior change (test-only + comment).
