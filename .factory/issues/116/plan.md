# Issue #116 — plan (library card titles, two-line)

Blocked by #113 — claimed only after #113 is `factory:done`. Worktree:
`Learnflex-wt-116`, branch `factory/issue-116-library-titles`, base = main
at branch creation (rebase onto current main at claim time if main moved).

## Problem (from issue)

Cards ~104px wide, titles clamped to 1 line over the thumbnail
(`VideoCard.titleMaxLines = 1`), full filenames as titles → adjacent
episodes sharing long prefixes are indistinguishable in the grid.

## Frozen contract (v1 scope of the filed proposal)

1. **Wider cards**: folder rows show about four cards + the More tile
   instead of six (width via `LibrarySize` tokens in the sizing manager;
   grid views keep their column logic but gain card height for the title block).
2. **Title below thumbnail**, two tiers:
   - Primary: episode-identifying part, semibold, clamp **2 lines**
     (`titleMaxLines` 1 → 2, single shared constant — folder cards follow).
   - Secondary: remaining technical tokens (year/codec/resolution/release
     suffix) in smaller muted text, **only when the split is confident**.
   - Split logic lives in `library_labels.dart` as a pure function
     (e.g. strip a trailing run of dotted/space-separated technical tokens);
     uncertain → whole string stays primary, no secondary line. Unit tests
     for the splitter (typical filename, dotted filename, no-token filename).
3. **Full title available**: card semantics/tooltip carries the complete
   original title string.
4. Thumbnail, duration badge, progress/watched marks unchanged.

Out of scope: renaming/re-parsing stored titles, domain entity changes,
folder logic changes beyond card rendering, secondary-line when split uncertain.

## Phases

1. **ui** (`factory-ui`): splitter + tests, card layout (video_card,
   folder_card), size tokens (`LibrarySize` in sizing manager), library
   widget tests updated (title finders may change with layout).
   Owned: `app/lib/features/library/presentation/**`,
   `app/lib/core/design/sizing_manager.dart`, library test mirrors.
   Verify in-phase: library tests + analyze.
2. **verify**: full `flutter test` (baseline now 0 failures after #113 —
   any failure is this issue's), diff vs plan contract.
3. **commit** (fix commit + artifacts commit, named paths).

## Existing symbols

`VideoCard.titleMaxLines` (shared constant), `videoTitle()` in
`library_labels.dart`, `LibrarySize` tokens, `FrameBadge`/`FrameProgress`
marks — reuse all; the only new code is the label splitter + layout.
