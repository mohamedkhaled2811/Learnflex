# Media Library & Homepage Cleanup Plan

> Working plan for the `frontend/redesign-homepage` branch changes. Updated as
> each step lands; a step is done when its commit exists and `flutter analyze`,
> `flutter test` and, where the sidecar changed, `uv run pytest` are green.
>
> Status: every step has landed; the one open point is the sidecar failures
> listed under step 8, which this branch did not cause.

## Goal

Turn the folder viewer into a media library the learner fills with folders, and
clean up the homepage and the player to match.

Decisions taken with the learner:

- The homepage shows **one catalog of everything**: every video under every
  added folder, its subfolders included. Superseded by step 9: the catalog is
  now browsed a folder at a time.
- The folders are **rescanned whenever the library is read** (launch, returning
  from the player, the settings dialog closing), plus a **refresh control** in
  the header. No filesystem watcher.
- Folders are **added from the homepage** (plus in the videos section) and
  **managed in the settings dialog**, which owns the list.

## Steps

### 1. Feed panel reads one stream — done (`refactor(feed): read the panel as one stream`)

- [x] Drop `FeedTab`, `FeedState.tab`, `selectTab`, `FeedList.tab` and `PillTabs`.
- [x] The panel's header is its title, no tabs.
- [x] Remove the now-unused `panelCards` / `panelChat` lines from both ARBs.

### 2. Sidecar reads a library of folders — done (`feat(sidecar): read the library from added folders, recursively`)

- [x] `media_folders` setting replaces `last_folder`.
- [x] `GET /library` returns `{folders, videos, resume}` for every added folder,
      walked recursively, hidden names skipped, deduplicated across nested roots.
- [x] `POST /library/folders` and `DELETE /library/folders?path=` add and drop one.
- [x] ffprobe answers cached per file by size and modification time.
- [x] `MediaRepository.by_paths` chunks its query.
- [x] Tests: recursive scan, natural order, dedupe, progress/resume, add/remove.

### 3. Settings manages the media folders — done (`feat(settings): manage the folders the library reads`)

- [x] `MediaFolder` entity, repository, API repository, three usecases.
- [x] `MediaFoldersCubit` / state; section in the settings dialog, applied at once.
- [x] `AppIcons.add` and `AppIcons.refresh`, with their catalog checks.
- [x] Tests: repository, cubit, dialog with the section.

### 4. The library is one catalog — done (`feat(library): show the media library as one catalog`)

- [x] `MediaLibrary` entity (`LibraryFolder`, videos, resume, featured,
      `folderOf`, `isSeries`) and DTO; old folder entity and DTO deleted.
- [x] Repository and cubit read the catalog; `addFolder(path)` uses the settings
      usecase and rereads the library.
- [x] Screen: no folders yet → add the first; otherwise hero + one grid.
- [x] Header: search, refresh, settings, learner; no folder button.
- [x] Videos section: plus adds a folder; counts say videos · folders.
- [x] L10n: `searchLibrary`, `refreshLibrary`, `folderCount`,
      `couldntReadLibrary`; folder-specific lines reworded; dead keys removed.
- [x] Tests: DTO, entity, library screen (catalog, filter, search, refresh,
      first-run).

### 5. Hero shows only what it needs — done, with step 4

- [x] Keep the video to resume, its line and time left, the play button and the
      words coming up; the breadcrumb names the added folder.
- [x] Remove the unused stats, level, title, status tag and "Start over" button,
      and the pieces only they used.

### 6. Player: full-width bar, panel above it — done (`refactor(player): run the control bar full width under the panel`)

- [x] Control bar spans the window; the panel sits above it and stops short of
      the bar.
- [x] One toggle for the panel, at one place whether it is open or closed.
- [x] Remove the commented-out settings/profile buttons, and the slow-replay,
      frame-step and blur buttons with their now-dead parameters.
- [x] Subtitles stay clear of the panel.

### 7. Cards save themselves, and can be dropped — done (`feat(feed): copy every card into the vocabulary and let the X drop it`)

> Moved off this branch: the commit stays on `frontend/redesign-homepage`, with
> the translation and review work, and is not part of the media library.

- [x] Every card is copied into the vocabulary as soon as it is translated:
      `FeedState.cardsToSave` names them and the player screen saves each one
      once, leaving out the cards already on their way.
- [x] The card's X drops it from the feed and deletes the vocabulary entry the
      session copied in, and puts the card back in the cache as one not saved,
      so clicking the word again copies it in again. A card the learner already
      had in the vocabulary before this session has no id to delete, so the X
      only takes it out of the feed: re-saving it would set the word back to
      learning.
- [x] Remove the Save and "I know this" buttons and their actions; `saved` and
      `iKnowThis` leave both ARBs.
- [x] Tests: `cardsToSave` (made, still being made, already in the vocabulary,
      saved), `removeEntry` leaving the card unsaved in the cache, and the
      card's remaining actions.

### 8. Verify — done for the app

- [x] `flutter analyze` and `flutter test` green in `app/` (622 tests).
- [x] `uv run pytest` run in `sidecar/`: 902 passed, 17 failed. The library,
      API and settings tests this branch touched pass (13 passed). The 17 are in
      `test_word_picker` (lemmatising an English sentence answers nothing),
      `test_deck_builder` and one `test_vocabulary` export, and come from the
      language data missing in this environment, not from the branch.

### 9. Browse the library a folder at a time

Decided with the learner after step 4 landed, replacing "no folder-at-a-time
browsing":

- [x] A video straight inside an added folder is listed as itself.
- [x] A folder holding one video, its subfolders included, is listed as that
      video; one holding more is a folder card that opens to its contents.
- [x] The same rules apply inside every subfolder; a folder holding only one
      subfolder opens straight into it.
- [x] No file is skipped for its length or name: every video counts.
- [x] Filters count the browsed folder's videos and keep a folder while any of
      its videos matches; the search lists matches from the whole library.
- [x] A back button and a trail lead up; the scroll position is restored.
