import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Two sentences come out of what a question is about: the one the learner reads
/// over the ask box and under their question, and the one the model is told.
///
/// Only the first is translated. `AskAbout.selection` is the second, and it is
/// written where the domain entity is, so the interface's wording has nowhere to
/// be sent from — the type of `AskQuestion`'s parameter is `AskAbout`, and a
/// `String` will not compile where a prompt is written.
///
/// This holds the other half of that up: the chip's wording is read in exactly
/// one place. A second reader is a second sentence somebody could hand to the
/// chat by accident, and that is how `Reckless — في «line 3»` reached the model
/// in the first place.
void main() {
  /// The file that owns the wording, compared with '/' because a path from the
  /// filesystem carries the platform's separator.
  const owner = 'lib/features/feed/presentation/feed_labels.dart';

  test('the words a question is about are worded in one place', () {
    final readers = [
      for (final file in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') && !_isGenerated(file.path))
          for (final (number, line) in file.readAsLinesSync().indexed)
            if (line.contains('.wordInLine'))
              '${file.path.replaceAll(r'\', '/')}:${number + 1}',
    ];

    expect(
      readers,
      hasLength(1),
      reason: 'these read the localized wording:\n${readers.join('\n')}',
    );
    expect(readers.single, startsWith(owner));
  });
}

/// The generated localizations declare the line; nothing reads it there.
bool _isGenerated(String path) => path.replaceAll(r'\', '/').contains('/l10n/');
