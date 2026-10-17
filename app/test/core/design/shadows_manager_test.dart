/// A shadow drawn by hand is how a lift drifts: the fall and blur change in the
/// shadows manager, and every screen that built its own `BoxShadow` keeps the
/// old one. The catalog is only worth having if nothing else builds a shadow
/// for itself.
///
/// This test reads the checkout and fails on any shadow construct under `lib/`
/// but `shadows_manager.dart` — the same source-scanning guard the icon catalog
/// and the design tokens use. Naming a shadow is not one of these: the
/// `shadows:` and `shadowColor:` arguments are part of a widget's style, and
/// their values still come from the manager.
///
/// Only `lib/` is held to it. A test asserting what the manager holds is not a
/// widget drawing its own shadow.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A line that carries no code: a line comment, or a continuation line inside a
/// block or doc comment. Prose that names a shadow is not a widget drawing one.
bool _isComment(String line) {
  final text = line.trimLeft();
  return text.startsWith('//') || text.startsWith('/*') || text.startsWith('*');
}

/// The manager itself, which is where the shadows belong. Compared with '/'
/// because a path from the filesystem carries the platform's separator.
bool _isManager(String path) =>
    path.replaceAll(r'\', '/').endsWith('/design/shadows_manager.dart');

/// A shadow built by hand: `BoxShadow` and the text `Shadow`. The lower-case
/// `shadowColor` and `shadows` arguments are not these — the `\b` before the
/// capital rejects them.
final _hardCoded = RegExp(r'\b(?:Box)?Shadow\b');

void main() {
  test('no hard-coded shadow outside the shadows manager', () {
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
          'these build a shadow by hand instead of through the manager:\n'
          '${offenders.join('\n')}',
    );
  });
}
