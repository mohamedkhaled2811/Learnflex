# Issue #123 — plan (over-fitted test sweep)

Stacked on #116 branch tip `78cdfad` (PR #120 base chain; rebase onto main
after #120 merges). Worktree `Learnflex-wt-123`.

## Doctrine (from issue body)

Keep: logic tests (input→output), behavior contracts (user-visible strings,
semantics names/flags, navigation/state outcomes, sidecar calls), source-scan
guards (architecture/design/l10n/arb/input/paths). Remove: widget presence by
type/key for layout, ancestry/descendant structure, geometry/position,
style-property assertions.

## Audit baseline (whole suite at audit time)

100 files / ~679 tests: A logic ~517 keep, A/B copy fns ~20 keep, C guards ~20
keep, B behavior files keep, D whole-file 2 files (5 tests), D-only tests in
mixed files ~9, D assertions inside behavior tests ~25. Plus #116-added
duration-position/disc/dim/cursor assertions on this stack.

## Execution (single ui phase, test-only edits)

Delete files: `test/core/widgets/focus_indicator_test.dart`,
`test/core/design/theme_manager_test.dart`.

Delete D-only tests: subtitle_overlay border test; deck_and_transcription
provider-in-tree group (4); pre_watch DropdownButton-absence test; hero
"falls back to nothing" byKey test; design_lab backdrop-color scan +
picker-presence tests.

Strip D assertions (keep tests): LinearProgressIndicator byType/value
(pre_watch, word_card_view, deck_and_transcription); library_screen
descendant FolderCard>VideoCard + hero-scoped descendant asserts; hero
AnimatedOpacity values + byType screen asserts + tapAt geometry; settings
ChoiceChip.selected prop + duplicate count; word_card ancestor onPressed;
provider_dialog byType absence + widget onPressed; profile_picker ancestor
onPressed; routes_manager widget prop read; #116 duration rect/quadrant/
DurationBadge-ancestor asserts + hover disc/dim/cursor structure asserts.

Keep: all logic tests, semantics name/flag tests, slider value/action tests,
key→sidecar tests, clipboard/dialog-result tests, overflow smoke checks,
duration TEXT presence (user-visible string), splitter + hover state-machine
tests (fake-engine counts/timing = logic).

Also: fix stale thumbBadge comment in color_manager.dart ("hover play" —
badge now duration-only). No production behavior changes.

## Verify

Full `flutter test` green (count drops by deletions — report before/after
counts), `flutter analyze` clean, diff confined to test files + that comment.
