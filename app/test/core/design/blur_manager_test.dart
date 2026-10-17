/// A blur chosen by hand is how a frost drifts: the sigma changes in the blur
/// manager, and every screen that called `ImageFilter.blur` for itself keeps
/// the old one. The catalog is only worth having if nothing else builds a blur
/// for itself.
///
/// This test reads the checkout and fails on any `ImageFilter.blur` or
/// `MaskFilter.blur` under `lib/` but `blur_manager.dart` — the same
/// source-scanning guard the icon catalog and the design tokens use. Asking for
/// a filter by name is not one of these: `ImageFiltered(imageFilter: ...)`
/// takes the filter the manager built.
///
/// Only `lib/` is held to it. A test asserting what the manager holds is not a
/// widget blurring its own picture.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A line that carries no code: a line comment, or a continuation line inside a
/// block or doc comment. Prose that names a blur is not a widget building one.
bool _isComment(String line) {
  final text = line.trimLeft();
  return text.startsWith('//') || text.startsWith('/*') || text.startsWith('*');
}

/// The manager itself, which is where the blurs belong. Compared with '/'
/// because a path from the filesystem carries the platform's separator.
bool _isManager(String path) =>
    path.replaceAll(r'\', '/').endsWith('/design/blur_manager.dart');

/// A blur built by hand: the two filters that take a sigma.
final _hardCoded = RegExp(r'\b(?:Image|Mask)Filter\.blur\b');

void main() {
  test('no hard-coded blur outside the blur manager', () {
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
          'these build a blur by hand instead of through the manager:\n'
          '${offenders.join('\n')}',
    );
  });
}
