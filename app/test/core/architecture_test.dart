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
/// The second rule is where in a feature a wire shape may be read: the DTOs
/// that hold one live under `data/`, so a feature's `domain/` — its value types
/// and the interfaces it declares — reads no JSON and passes no raw map. A
/// `fromJson` on a domain entity is the defect: it ties the value type to the
/// sidecar's spelling and puts parsing above the layer that owns the transport.
///
/// Only `lib/` is held to them. A test asserting a rule is not the app breaking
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

/// A feature's domain layer: its value types and the interfaces it declares.
bool _isDomain(String path) => path.replaceAll(r'\', '/').contains('/domain/');

/// Reading or writing JSON, or a raw map crossing a repository interface: the
/// shapes a DTO under `data/` exists to keep out of the domain.
final _wireRead = RegExp(
  r'\b(?:fromJson|toJson|jsonDecode|jsonEncode)\b|Map<\s*String\s*,\s*dynamic\s*>',
);

void main() {
  test('core imports no feature, except the composition root', () {
    final offenders = <String>[];
    final files = Directory('lib/core')
        .listSync(recursive: true)
        .whereType<File>();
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
      reason:
          'core is the layer features build on; these reach back up:\n'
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
      reason:
          'core/di/injection.dart no longer imports a feature, so the '
          'exception above is stale',
    );
  });

  test('a feature domain reads no wire', () {
    final offenders = <String>[];
    final files = Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>();
    for (final file in files) {
      if (!file.path.endsWith('.dart') || !_isDomain(file.path)) continue;
      for (final (number, line) in file.readAsLinesSync().indexed) {
        if (_isComment(line) || !_wireRead.hasMatch(line)) continue;
        offenders.add('${file.path}:${number + 1}  ${line.trim()}');
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'a wire shape belongs in a DTO under data/; these parse or pass '
          'one in domain:\n${offenders.join('\n')}',
    );
  });

  test('a feature data layer still reads the wire', () {
    // Holds the rule above honest: if no DTO existed, the guard would pass for
    // the wrong reason.
    final files = Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>();
    expect(
      files.any(
        (file) =>
            file.path.endsWith('.dart') &&
            !file.path.replaceAll(r'\', '/').contains('/domain/') &&
            _wireRead.hasMatch(file.readAsStringSync()),
      ),
      isTrue,
      reason:
          'no file under lib/features/data/ reads the wire, so the DTO '
          'convention the guard above holds has no home',
    );
  });
}
