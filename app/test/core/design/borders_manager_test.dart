/// A border drawn by hand is how an outline drifts: the hairline changes in the
/// borders manager, and every screen that spelled out its own `Border.all`
/// keeps the old one. The catalog is only worth having if nothing else draws a
/// line for itself.
///
/// This test reads the checkout and fails on any border construct under `lib/`
/// but `borders_manager.dart` — the same source-scanning guard the icon catalog
/// and the design tokens use. A corner radius is not one of these: `AppRadii`
/// owns those, and `BorderRadius` stays at the call site.
///
/// Only `lib/` is held to it. A test asserting what the manager holds is not a
/// widget drawing its own border.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A line that carries no code: a line comment, or a continuation line inside a
/// block or doc comment. Prose that names a border is not a widget drawing one.
bool _isComment(String line) {
  final text = line.trimLeft();
  return text.startsWith('//') || text.startsWith('/*') || text.startsWith('*');
}

/// The manager itself, which is where the borders belong. Compared with '/'
/// because a path from the filesystem carries the platform's separator.
bool _isManager(String path) =>
    path.replaceAll(r'\', '/').endsWith('/design/borders_manager.dart');

/// A border written by hand: `Border` and its directional form, a `BorderSide`,
/// the input borders, and the shapes that carry a side. `BorderRadius` is not
/// one of these — the `\b` after `Border` sees the `R` and rejects the match.
final _hardCoded = RegExp(
  r'\bBorder(?:Side|Directional)?\b'
  r'|InputBorder\b'
  r'|RoundedRectangleBorder\b'
  r'|StadiumBorder\b'
  r'|CircleBorder\b'
  r'|BeveledRectangleBorder\b'
  r'|ContinuousRectangleBorder\b',
);

void main() {
  test('no hard-coded border outside the borders manager', () {
    final offenders = <String>[];
    final files = Directory('lib').listSync(recursive: true).whereType<File>();
    for (final file in files) {
      if (!file.path.endsWith('.dart') || _isManager(file.path)) continue;
      for (final (number, line) in file.readAsLinesSync().indexed) {
        if (_isComment(line) || !_hardCoded.hasMatch(line)) continue;
        offenders.add('${file.path}:${number + 1}  ${line.trim()}');
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'these draw a border by hand instead of through the manager:\n'
          '${offenders.join('\n')}',
    );
  });
}
