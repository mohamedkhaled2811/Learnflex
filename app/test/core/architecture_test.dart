/// `core/` is the layer every feature builds on: the design managers, the
/// strings, the sidecar client, the shared widgets. A feature already imports
/// core, so core importing a feature would close a cycle and the layer could no
/// longer be read, reused or tested on its own.
///
/// The one exception is `core/di/injection.dart`, the composition root whose
/// whole job is to call every feature's registration module. This test reads
/// `lib/core/` and fails on any other feature import, package or relative. It
/// is the same source-scanning guard the design tokens and the icon catalog
/// use.
///
/// Only `lib/` is held to it. A test asserting the rule is not the app breaking
/// it.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A feature import or export: a package path under `features/`, or a relative
/// path that walks into one.
final _featureImport = RegExp(
  r"(?:import|export)\s+'(?:package:learnflex/features/|[^']*/features/)",
);

/// A line that carries no code: a line comment, or a continuation line inside a
/// block or doc comment. Prose that names a feature is not a dependency on one.
bool _isComment(String line) {
  final text = line.trimLeft();
  return text.startsWith('//') || text.startsWith('/*') || text.startsWith('*');
}

/// The composition root, which exists to know every feature. Compared with '/'
/// because a path from the filesystem carries the platform's separator.
bool _isCompositionRoot(String path) =>
    path.replaceAll(r'\', '/').endsWith('/di/injection.dart');

void main() {
  test('core imports no feature, except the composition root', () {
    final offenders = <String>[];
    final files = Directory('lib/core').listSync(recursive: true).whereType<File>();
    for (final file in files) {
      if (!file.path.endsWith('.dart') || _isCompositionRoot(file.path)) {
        continue;
      }
      for (final (number, line) in file.readAsLinesSync().indexed) {
        if (_isComment(line) || !_featureImport.hasMatch(line)) continue;
        offenders.add('${file.path}:${number + 1}  ${line.trim()}');
      }
    }

    expect(
      offenders,
      isEmpty,
      reason: 'core is the layer features build on; these reach back up:\n'
          '${offenders.join('\n')}',
    );
  });

  test('the composition root still wires a feature', () {
    // Holds the exception honest: if injection.dart stopped importing features,
    // the rule above would pass for the wrong reason.
    final root = File('lib/core/di/injection.dart').readAsStringSync();
    expect(
      _featureImport.hasMatch(root),
      isTrue,
      reason: 'core/di/injection.dart no longer imports a feature, so the '
          'exception above is stale',
    );
  });
}
