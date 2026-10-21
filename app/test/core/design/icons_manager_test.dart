/// The catalog in `icons_manager.dart` is only worth having if every screen
/// draws through it. A widget that writes `Icons.play_arrow_rounded` for itself
/// is how a set drifts: the glyph changes in the manager, and the screens that
/// copied it keep the old one.
///
/// The first test holds the catalog to the glyphs it names, so a name cannot be
/// repointed by accident. The second reads the checkout and fails on an `Icons.`
/// anywhere under `lib/` but the manager — the same source-scanning guard the
/// design tokens use.
///
/// Only `lib/` is held to it. A test asserting what the catalog holds is not a
/// widget drawing its own icon.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/design/icons_manager.dart';

/// Every name in the catalog, and the glyph it stands for. Spelled out because
/// Dart cannot walk a class's members: a new constant gets its check by being
/// added here, and a changed glyph shows up as a diff rather than as a screen
/// that quietly draws something else.
const _catalog = <String, IconData>{
  'AppIcons.back': AppIcons.back,
  'AppIcons.forward': AppIcons.forward,
  'AppIcons.arrowForward': AppIcons.arrowForward,
  'AppIcons.expand': AppIcons.expand,
  'AppIcons.close': AppIcons.close,
  'AppIcons.play': AppIcons.play,
  'AppIcons.pause': AppIcons.pause,
  'AppIcons.replay': AppIcons.replay,
  'AppIcons.skipNext': AppIcons.skipNext,
  'AppIcons.volumeUp': AppIcons.volumeUp,
  'AppIcons.volumeOff': AppIcons.volumeOff,
  'AppIcons.fullscreen': AppIcons.fullscreen,
  'AppIcons.fullscreenExit': AppIcons.fullscreenExit,
  'AppIcons.subtitles': AppIcons.subtitles,
  'AppIcons.translate': AppIcons.translate,
  'AppIcons.frontHand': AppIcons.frontHand,
  'AppIcons.graphicEq': AppIcons.graphicEq,
  'AppIcons.visibility': AppIcons.visibility,
  'AppIcons.visibilityOff': AppIcons.visibilityOff,
  'AppIcons.folder': AppIcons.folder,
  'AppIcons.folderOpen': AppIcons.folderOpen,
  'AppIcons.search': AppIcons.search,
  'AppIcons.add': AppIcons.add,
  'AppIcons.refresh': AppIcons.refresh,
  'AppIcons.history': AppIcons.history,
  'AppIcons.check': AppIcons.check,
  'AppIcons.checkRounded': AppIcons.checkRounded,
  'AppIcons.checkCircle': AppIcons.checkCircle,
  'AppIcons.edit': AppIcons.edit,
  'AppIcons.delete': AppIcons.delete,
  'AppIcons.undo': AppIcons.undo,
  'AppIcons.copy': AppIcons.copy,
  'AppIcons.uploadFile': AppIcons.uploadFile,
  'AppIcons.tune': AppIcons.tune,
  'AppIcons.chat': AppIcons.chat,
  'AppIcons.bookmarkAdd': AppIcons.bookmarkAdd,
  'AppIcons.bookmarkAdded': AppIcons.bookmarkAdded,
  'AppIcons.bookmarks': AppIcons.bookmarks,
};

/// The glyph each name above is expected to draw, under the same name.
const _expected = <String, IconData>{
  'AppIcons.back': Icons.chevron_left_rounded,
  'AppIcons.forward': Icons.chevron_right_rounded,
  'AppIcons.arrowForward': Icons.arrow_forward_rounded,
  'AppIcons.expand': Icons.keyboard_arrow_down_rounded,
  'AppIcons.close': Icons.close_rounded,
  'AppIcons.play': Icons.play_arrow_rounded,
  'AppIcons.pause': Icons.pause_rounded,
  'AppIcons.replay': Icons.replay_rounded,
  'AppIcons.skipNext': Icons.skip_next_rounded,
  'AppIcons.volumeUp': Icons.volume_up_rounded,
  'AppIcons.volumeOff': Icons.volume_off_rounded,
  'AppIcons.fullscreen': Icons.fullscreen_rounded,
  'AppIcons.fullscreenExit': Icons.fullscreen_exit_rounded,
  'AppIcons.subtitles': Icons.subtitles_outlined,
  'AppIcons.translate': Icons.translate_rounded,
  'AppIcons.frontHand': Icons.front_hand_outlined,
  'AppIcons.graphicEq': Icons.graphic_eq_rounded,
  'AppIcons.visibility': Icons.visibility_outlined,
  'AppIcons.visibilityOff': Icons.visibility_off_outlined,
  'AppIcons.folder': Icons.folder_outlined,
  'AppIcons.folderOpen': Icons.folder_open_rounded,
  'AppIcons.search': Icons.search_rounded,
  'AppIcons.add': Icons.add_rounded,
  'AppIcons.refresh': Icons.refresh_rounded,
  'AppIcons.history': Icons.history_rounded,
  'AppIcons.check': Icons.check,
  'AppIcons.checkRounded': Icons.check_rounded,
  'AppIcons.checkCircle': Icons.check_circle_outline_rounded,
  'AppIcons.edit': Icons.edit_outlined,
  'AppIcons.delete': Icons.delete_outline_rounded,
  'AppIcons.undo': Icons.undo_rounded,
  'AppIcons.copy': Icons.copy_rounded,
  'AppIcons.uploadFile': Icons.upload_file_rounded,
  'AppIcons.tune': Icons.tune_rounded,
  'AppIcons.chat': Icons.chat_bubble_outline_rounded,
  'AppIcons.bookmarkAdd': Icons.bookmark_add_outlined,
  'AppIcons.bookmarkAdded': Icons.bookmark_added_rounded,
  'AppIcons.bookmarks': Icons.bookmarks_outlined,
};

/// A line that carries no code: a line comment, or a continuation line inside a
/// block or doc comment. Prose that names an icon is not a widget drawing one.
bool _isComment(String line) {
  final text = line.trimLeft();
  return text.startsWith('//') || text.startsWith('/*') || text.startsWith('*');
}

/// The manager itself, which is where the glyphs belong. Compared with '/'
/// because a path from the filesystem carries the platform's separator.
bool _isCatalog(String path) =>
    path.replaceAll(r'\', '/').endsWith('/design/icons_manager.dart');

/// A material icon written by hand: `Icons.` as a whole word, so `AppIcons.`
/// (a leading identifier character) is not one.
final _hardCoded = RegExp(r'\bIcons\.');

void main() {
  test('every name draws the glyph the catalog promises', () {
    expect(_catalog, isNotEmpty, reason: 'the catalog was read as empty');

    for (final MapEntry(key: name, value: actual) in _catalog.entries) {
      expect(
        actual,
        _expected[name],
        reason: '$name no longer draws the glyph the app was built around',
      );
    }
  });

  test('no hard-coded icon outside the icons manager', () {
    final offenders = <String>[];
    final files = Directory('lib').listSync(recursive: true).whereType<File>();
    for (final file in files) {
      if (!file.path.endsWith('.dart') || _isCatalog(file.path)) continue;
      for (final (number, line) in file.readAsLinesSync().indexed) {
        if (_isComment(line) || !_hardCoded.hasMatch(line)) continue;
        offenders.add('${file.path}:${number + 1}  ${line.trim()}');
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'these name an icon by hand instead of through the catalog:\n'
          '${offenders.join('\n')}',
    );
  });
}
