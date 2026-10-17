/// The keys the app binds are the manager's to name. A screen that writes
/// `LogicalKeyboardKey.space` for itself is how a shortcut drifts: the key
/// changes in the manager, and the screen that copied it keeps the old one —
/// and two screens can no longer be read against each other to see what is
/// taken.
///
/// The first test holds the catalog to the keys it names, so a binding cannot be
/// repointed by accident. The second reads the checkout and fails on a
/// `LogicalKeyboardKey.` anywhere under `lib/` but the manager — the same
/// source-scanning guard the icon catalog and the design tokens use. The third
/// holds the player's own keys apart, because one key running two actions on the
/// same screen is a binding the learner cannot reach.
///
/// Only `lib/` is held to it. A test asserting what the catalog holds is not a
/// screen binding its own key.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/design/shortcuts_manager.dart';

/// Every name in the catalog, and the key it stands for. Spelled out because
/// Dart cannot walk a class's members: a new constant gets its check by being
/// added here, and a changed key shows up as a diff rather than as a shortcut
/// that quietly does something else.
const _catalog = <String, LogicalKeyboardKey>{
  'AppKeys.playPause': AppKeys.playPause,
  'AppKeys.seekBack': AppKeys.seekBack,
  'AppKeys.seekForward': AppKeys.seekForward,
  'AppKeys.replayLine': AppKeys.replayLine,
  'AppKeys.replayLineSlow': AppKeys.replayLineSlow,
  'AppKeys.translateLine': AppKeys.translateLine,
  'AppKeys.ask': AppKeys.ask,
  'AppKeys.toggleBlur': AppKeys.toggleBlur,
  'AppKeys.toggleNativeLine': AppKeys.toggleNativeLine,
  'AppKeys.togglePanel': AppKeys.togglePanel,
  'AppKeys.fullscreen': AppKeys.fullscreen,
  'AppKeys.offsetEarlier': AppKeys.offsetEarlier,
  'AppKeys.offsetLater': AppKeys.offsetLater,
  'AppKeys.leave': AppKeys.leave,
  'AppKeys.quizKnown': AppKeys.quizKnown,
  'AppKeys.quizUnknown': AppKeys.quizUnknown,
  'AppKeys.reveal': AppKeys.reveal,
  'AppKeys.revealAlt': AppKeys.revealAlt,
  'AppKeys.openCard': AppKeys.openCard,
  'AppKeys.openCardAlt': AppKeys.openCardAlt,
};

/// The key each name above is expected to bind.
const _expected = <String, LogicalKeyboardKey>{
  'AppKeys.playPause': LogicalKeyboardKey.space,
  'AppKeys.seekBack': LogicalKeyboardKey.arrowLeft,
  'AppKeys.seekForward': LogicalKeyboardKey.arrowRight,
  'AppKeys.replayLine': LogicalKeyboardKey.keyR,
  'AppKeys.replayLineSlow': LogicalKeyboardKey.keyS,
  'AppKeys.translateLine': LogicalKeyboardKey.keyC,
  'AppKeys.ask': LogicalKeyboardKey.keyA,
  'AppKeys.toggleBlur': LogicalKeyboardKey.keyB,
  'AppKeys.toggleNativeLine': LogicalKeyboardKey.keyL,
  'AppKeys.togglePanel': LogicalKeyboardKey.keyT,
  'AppKeys.fullscreen': LogicalKeyboardKey.keyF,
  'AppKeys.offsetEarlier': LogicalKeyboardKey.bracketLeft,
  'AppKeys.offsetLater': LogicalKeyboardKey.bracketRight,
  'AppKeys.leave': LogicalKeyboardKey.escape,
  'AppKeys.quizKnown': LogicalKeyboardKey.keyK,
  'AppKeys.quizUnknown': LogicalKeyboardKey.keyD,
  'AppKeys.reveal': LogicalKeyboardKey.space,
  'AppKeys.revealAlt': LogicalKeyboardKey.enter,
  'AppKeys.openCard': LogicalKeyboardKey.enter,
  'AppKeys.openCardAlt': LogicalKeyboardKey.space,
};

/// The keys the player binds to actions of its own, which must not share one.
const _playerKeys = [
  AppKeys.playPause,
  AppKeys.seekBack,
  AppKeys.seekForward,
  AppKeys.replayLine,
  AppKeys.replayLineSlow,
  AppKeys.translateLine,
  AppKeys.ask,
  AppKeys.toggleBlur,
  AppKeys.toggleNativeLine,
  AppKeys.togglePanel,
  AppKeys.fullscreen,
  AppKeys.offsetEarlier,
  AppKeys.offsetLater,
  AppKeys.leave,
];

/// A line that carries no code: a line comment, or a continuation line inside a
/// block or doc comment. Prose that names a key is not a screen binding one.
bool _isComment(String line) {
  final text = line.trimLeft();
  return text.startsWith('//') || text.startsWith('/*') || text.startsWith('*');
}

/// The manager itself, which is where the keys belong. Compared with '/' because
/// a path from the filesystem carries the platform's separator.
bool _isCatalog(String path) =>
    path.replaceAll(r'\', '/').endsWith('/design/shortcuts_manager.dart');

/// A key written by hand: `LogicalKeyboardKey.` as a whole word.
final _hardCoded = RegExp(r'\bLogicalKeyboardKey\.');

void main() {
  test('every name binds the key the catalog promises', () {
    expect(_catalog, isNotEmpty, reason: 'the catalog was read as empty');

    for (final MapEntry(key: name, value: actual) in _catalog.entries) {
      expect(
        actual,
        _expected[name],
        reason: '$name no longer binds the key the app was built around',
      );
    }

    expect(AppKeys.grades, hasLength(4), reason: 'four grades, four keys');
  });

  test('no two player keys do different things', () {
    expect(
      _playerKeys.toSet(),
      hasLength(_playerKeys.length),
      reason:
          'two of the player keys above are the same key, so one of the '
          'actions it runs can never be reached',
    );
  });

  test('no hard-coded key outside the shortcuts manager', () {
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
          'these bind a key by hand instead of through the manager:\n'
          '${offenders.join('\n')}',
    );
  });
}
