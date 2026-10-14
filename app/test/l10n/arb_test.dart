import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/strings/l10n.dart';

/// Every language the interface ships, keyed by its code, as its ARB file has
/// it. The ARB files are the source of truth; `AppLocalizations` is generated
/// from them, so these are the tests that keep them honest.
Map<String, Map<String, Object?>> readArbs() => {
  for (final file in Directory('lib/l10n').listSync().whereType<File>())
    if (file.path.endsWith('.arb'))
      file.uri.pathSegments.last
              .replaceFirst('app_', '')
              .replaceFirst('.arb', ''):
          (json.decode(file.readAsStringSync()) as Map).cast<String, Object?>(),
};

/// The lines of [arb], without the `@`-prefixed metadata beside them.
Iterable<String> linesOf(Map<String, Object?> arb) =>
    arb.keys.where((k) => !k.startsWith('@'));

/// The names a line asks to be filled in with, as its metadata declares them.
Set<String> placeholders(Map<String, Object?> arb, String line) {
  final meta = arb['@$line'];
  if (meta is! Map) return const {};
  final holders = meta['placeholders'];
  if (holders is! Map) return const {};
  return holders.keys.cast<String>().toSet();
}

void main() {
  final arbs = readArbs();
  final english = arbs[defaultLanguage]!;

  test('the app draws in exactly the languages it ships', () {
    expect(arbs.keys.toSet(), interfaceLanguages.toSet());
    expect(
      AppLocalizations.supportedLocales
          .map((locale) => locale.languageCode)
          .toSet(),
      interfaceLanguages.toSet(),
    );
  });

  test('every language carries every line', () {
    final wanted = linesOf(english).toSet();
    for (final MapEntry(key: code, value: arb) in arbs.entries) {
      expect(linesOf(arb).toSet(), wanted, reason: '$code has a gap in it');
    }
  });

  test('no line is blank', () {
    for (final MapEntry(key: code, value: arb) in arbs.entries) {
      for (final line in linesOf(arb)) {
        expect(
          arb[line],
          isA<String>().having((s) => s.trim(), 'text', isNotEmpty),
          reason: '$code.$line',
        );
      }
    }
  });

  test('a line asks for the same things in every language', () {
    for (final line in linesOf(english)) {
      final wanted = placeholders(english, line);
      for (final MapEntry(key: code, value: arb) in arbs.entries) {
        expect(
          placeholders(arb, line),
          wanted,
          reason: '$code.$line fills in different things',
        );
      }
    }
  });

  test('a line that fills something in declares what it fills in', () {
    for (final line in linesOf(english)) {
      final text = english[line] as String;
      final wanted = placeholders(english, line);
      if (wanted.isEmpty) {
        expect(text.contains('{'), isFalse, reason: '$line has no metadata');
      } else {
        expect(text.contains('{'), isTrue, reason: '$line declares nothing');
      }
    }
  });
}
