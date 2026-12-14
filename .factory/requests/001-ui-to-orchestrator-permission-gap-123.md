# #123 ui phase — permission gap for two assigned test files

The #123 phase packet assigns test-only edits to two files that sit outside
the `factory-ui` edit globs in `factory.yaml` / `.opencode/agents/factory-ui.md`,
so the edit tool refuses them (`Permission denied: edit`):

- `app/test/features/library/hero_video_preview_test.dart`
  (assigned: delete "a file that cannot play falls back to nothing";
  strip AnimatedOpacity asserts and byType(VocabularyScreen/ReviewScreen)
  asserts; tapAt(800,140) judged borderline-kept — see ui report)
- `app/test/features/profiles/profile_picker_test.dart`
  (assigned: strip ancestor TextButton.onPressed isNull assert, keep
  POST/cubit asserts)

Neither path matches a ui glob (`app/test/features/*/presentation/**`,
`app/test/features/*_screen_test.dart`): both miss the `presentation/`
segment the other assigned files have.

Needed: either widen the ui globs (e.g. `app/test/features/library/*_test.dart`
and `app/test/features/profiles/*_test.dart`, or the broader test-file
pattern the packet assumes) or have the orchestrator apply these two files'
edits. Acceptance: the strips above land with `flutter test` green; no
production changes.

## Resolution (orchestrator, 2026-12-12)

Done both ways: orchestrator applied the two files' edits directly under the
escape hatch (`Acting as factory-ui — orchestrator`), AND widened the
Learnflex adapter preset so future branches own these paths
(`app/test/features/library/hero_video_preview_test.dart`,
`app/test/features/profiles/profile_picker_test.dart` added to ui globs;
factory repo + Learnflex main synced). Verify PASS (675 tests). Closed.
