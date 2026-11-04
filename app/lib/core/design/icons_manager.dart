import 'package:flutter/material.dart';

/// Every icon the app draws, in one place.
///
/// An icon is a design value like a colour or a size: a screen that writes
/// `Icons.play_arrow_rounded` for itself is how a set drifts, one control
/// keeping an old glyph after the rest were changed. The names below say what
/// the icon is for, so a screen reads as intent rather than as a glyph, and
/// swapping the glyph behind a name reaches every call site at once.
///
/// `test/core/design/icons_manager_test.dart` fails on an `Icons.` anywhere
/// under `lib/` but here.
abstract final class AppIcons {
  // Navigation and chrome.

  /// Back out of a screen, or slide a panel closed.
  static const back = Icons.chevron_left_rounded;

  /// Move on, or slide a panel open from the other side.
  static const forward = Icons.chevron_right_rounded;

  /// The arrow on a call to action.
  static const arrowForward = Icons.arrow_forward_rounded;

  /// Unfold a list or a menu that is shut.
  static const expand = Icons.keyboard_arrow_down_rounded;

  /// Dismiss a dialog, a search, or a selection.
  static const close = Icons.close_rounded;

  // Playback.

  static const play = Icons.play_arrow_rounded;
  static const pause = Icons.pause_rounded;

  /// Play the line again, or start a video over.
  static const replay = Icons.replay_rounded;

  /// Step forward one frame.
  static const skipNext = Icons.skip_next_rounded;

  static const volumeUp = Icons.volume_up_rounded;
  static const volumeOff = Icons.volume_off_rounded;
  static const fullscreen = Icons.fullscreen_rounded;
  static const fullscreenExit = Icons.fullscreen_exit_rounded;
  static const subtitles = Icons.subtitles_outlined;

  /// Translate a selection or a line.
  static const translate = Icons.translate_rounded;

  /// Hold the picture when an unknown word comes up.
  static const frontHand = Icons.front_hand_outlined;

  /// The speech-recognition mark, drawn as a moving equalizer.
  static const graphicEq = Icons.graphic_eq_rounded;

  /// Show or hide the blurred picture behind the glass.
  static const visibility = Icons.visibility_outlined;
  static const visibilityOff = Icons.visibility_off_outlined;

  // Library.

  static const folder = Icons.folder_outlined;
  static const folderOpen = Icons.folder_open_rounded;
  static const search = Icons.search_rounded;

  /// Add something to a list: a folder of videos, a word.
  static const add = Icons.add_rounded;

  /// Read the library's folders again, for the files added since.
  static const refresh = Icons.refresh_rounded;

  /// A video the learner has opened before.
  static const history = Icons.history_rounded;

  // Words, cards and review.

  /// The tick on a chosen option.
  static const check = Icons.check;

  /// A rounded tick: a watched video, or a word marked known.
  static const checkRounded = Icons.check_rounded;

  /// The review-finished mark.
  static const checkCircle = Icons.check_circle_outline_rounded;

  static const edit = Icons.edit_outlined;
  static const delete = Icons.delete_outline_rounded;

  /// Take back a word's known status.
  static const undo = Icons.undo_rounded;

  static const copy = Icons.copy_rounded;

  /// Import known words from a file.
  static const uploadFile = Icons.upload_file_rounded;

  /// Open the settings.
  static const tune = Icons.tune_rounded;

  /// Ask the assistant about a selection.
  static const chat = Icons.chat_bubble_outline_rounded;

  /// Save a word to the vocabulary, or show that it is saved.
  static const bookmarkAdd = Icons.bookmark_add_outlined;
  static const bookmarkAdded = Icons.bookmark_added_rounded;

  /// Open the vocabulary.
  static const bookmarks = Icons.bookmarks_outlined;
}
