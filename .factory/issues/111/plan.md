# Issue #111 — pilot plan

Vocabulary note action: verb-phrase label ("Add note") instead of bare noun ("Note").

## Frozen contract

- New l10n key `addNote`: EN "Add note", AR "إضافة ملاحظة" (verb phrase, matches
  `markKnown` style in both ARB files).
- `vocab_row.dart` note `ActionPill` label changes `context.l10n.note` → `context.l10n.addNote`.
- Existing `note` key stays if other surfaces use it; check usages before removing anything.
- Generated localizations (`app/lib/l10n/app_localizations*.dart`) regenerated via `flutter gen-l10n` in `app/`, not hand-edited.

## Phases

1. **ui** (`factory-ui`): ARB keys + generated l10n + `vocab_row.dart` + tests.
   Owned: `app/lib/features/vocabulary/presentation/**`, `app/lib/l10n/**`, `app/test/features/vocabulary/**`.
2. **verify** (`factory-verify`, read-only): `flutter analyze`, `flutter test`
   (baseline: 1 pre-existing failure in `library_screen_test` — "Show" finder;
   any additional failure is this issue's).
3. **commit** (`factory-committer`): one logical commit for the fix.

No domain/data phases: no contract, endpoint, or state changes. No UX pack
re-run in the pilot (source findings came from the whole-project export;
post-fix proof is widget tests + analyze). Pack re-run is the follow-up.

## Existing symbols (reuse scan)

- `ActionPill` (`app/lib/core/widgets/glass.dart`) — unchanged, reused as-is.
- l10n keys `noteOn`/`noteHint`/`noteLine` — unchanged.
- Vocabulary widget tests under `app/test/features/vocabulary/` — update expectations if they assert the old label.
