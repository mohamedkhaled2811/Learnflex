/// The design system is the one place a colour, a font weight or a font size is
/// written down. A widget that spells one out for itself is how a palette
/// drifts: the value changes in the manager, and every screen that copied it
/// keeps the old one — which is exactly what the title bar's white text, the
/// logo's indigo crossbar and the speed readout had each done.
///
/// Four of the managers can be held this way, because their values sit where a
/// search can see them: `Colors.x`, `FontWeight.wN`, `fontSize: N`, and a length
/// written straight into an argument that wants one — `markSize: 18`,
/// `width: 8`, `radius: 16`. A bare `0` or `1` is not one of those: it places a
/// thing rather than sizing it.
///
/// What no rule here reaches is a length inside a call of its own
/// (`EdgeInsets.all(16)`, `Duration(milliseconds: 200)`) and one built by
/// arithmetic (`size.width / 120`), where a designed length and a drawing look
/// the same to a search. Those stay a matter for review.
///
/// Only `lib/` is held to it. A test asserting what the design system holds is
/// not a widget writing its own value.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A value a widget must take from the design system rather than write itself.
class _Ban {
  const _Ban(this.what, this.pattern);

  /// Fills the test's name and its failure message: `colour`, `font weight`.
  final String what;

  final RegExp pattern;
}

final _bans = <_Ban>[
  _Ban(
    'colour',
    RegExp(r'Colors\.[a-z]|Color\(0x|Color\.from(?:ARGB|RGBO)\('),
  ),
  _Ban('font weight', RegExp(r'FontWeight\.w\d')),
  _Ban('font size', RegExp(r'fontSize:\s*[\d.]')),
  _Ban(
    'size',
    RegExp(
      r'(size|width|height|radius|spacing|inset|padding|margin|elevation|'
      r'indent)\s*:\s*(?!0(?![.\d])|1(?![.\d]))-?[\d.]',
      caseSensitive: false,
    ),
  ),
];

/// A line that carries no code: a line comment, or a continuation line inside a
/// block or doc comment. Prose that names a value is not a widget using one.
bool _isComment(String line) {
  final text = line.trimLeft();
  return text.startsWith('//') || text.startsWith('/*') || text.startsWith('*');
}

/// The managers themselves, which are where these values belong. Compared with
/// '/' because a path from the filesystem carries the platform's separator.
bool _isDesignSystem(String path) =>
    path.replaceAll(r'\', '/').contains('/design/');

/// The lines under `lib/` that write [ban], each as `path:line  source`.
List<String> _offenders(_Ban ban) {
  final found = <String>[];
  final files = Directory('lib').listSync(recursive: true).whereType<File>();
  for (final file in files) {
    if (!file.path.endsWith('.dart') || _isDesignSystem(file.path)) continue;
    for (final (number, line) in file.readAsLinesSync().indexed) {
      if (_isComment(line)) continue;
      if (ban.pattern.hasMatch(line)) {
        found.add('${file.path}:${number + 1}  ${line.trim()}');
      }
    }
  }
  return found;
}

void main() {
  for (final ban in _bans) {
    test('no hard-coded ${ban.what} outside the design system', () {
      final offenders = _offenders(ban);
      expect(
        offenders,
        isEmpty,
        reason: 'these write a ${ban.what} the design system owns:\n'
            '${offenders.join('\n')}',
      );
    });
  }
}
