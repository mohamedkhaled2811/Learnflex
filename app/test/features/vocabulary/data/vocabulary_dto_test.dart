import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/vocabulary/data/vocabulary_dto.dart';

Map<String, dynamic> entryJson({
  int? startMs = 24000,
  int? endMs = 27000,
  int? offsetMs = 0,
  int createdAt = 1791547200,
  int? dueAt,
}) => {
  'id': 4,
  'term': 'reckless',
  'lemma': 'reckless',
  'kind': 'word',
  'translation': 'متهور',
  'explanation': 'Not caring about the consequences.',
  'ipa': 'ˈrɛkləs',
  'sentence': 'He was reckless with it.',
  'notes': null,
  'status': 'learning',
  'media_title': 'one',
  'media_path': '/films/one.mkv',
  'file_exists': true,
  'start_ms': startMs,
  'end_ms': endMs,
  'offset_ms': offsetMs,
  'due_at': dueAt,
  'created_at': createdAt,
};

void main() {
  group('a saved word', () {
    test('is read from the sidecar\'s own names for it', () {
      final entry = VocabEntryDto.fromJson(entryJson()).toDomain();

      expect(entry.id, 4);
      expect(entry.term, 'reckless');
      expect(entry.lemma, 'reckless');
      expect(entry.kind, 'word');
      expect(entry.translation, 'متهور');
      expect(entry.explanation, 'Not caring about the consequences.');
      expect(entry.ipa, 'ˈrɛkləs');
      expect(entry.sentence, 'He was reckless with it.');
      expect(entry.status, 'learning');
      expect(entry.mediaTitle, 'one');
      expect(entry.fileExists, isTrue);
    });

    test('turns the millisecond keys into the clip\'s durations', () {
      final entry = VocabEntryDto.fromJson(
        entryJson(startMs: 24000, endMs: 27000),
      ).toDomain();

      expect(entry.start, const Duration(seconds: 24));
      expect(entry.end, const Duration(seconds: 27));
      expect(entry.canPlay, isTrue);
      // Two seconds before the line, one after it.
      expect(entry.clipFrom, const Duration(seconds: 22));
      expect(entry.clipTo, const Duration(seconds: 28));
    });

    test('shifts the clip by the film\'s subtitle offset', () {
      final entry = VocabEntryDto.fromJson(entryJson(offsetMs: 2000))
          .toDomain();

      expect(entry.offset, const Duration(seconds: 2));
      expect(entry.clipFrom, const Duration(seconds: 24));
      expect(entry.clipTo, const Duration(seconds: 30));
    });

    test('with no offset sent is one that is in sync', () {
      final entry = VocabEntryDto.fromJson(entryJson()..['offset_ms'] = null)
          .toDomain();

      expect(entry.offset, Duration.zero);
    });

    test('never opens a clip before the start of the film', () {
      final entry = VocabEntryDto.fromJson(
        entryJson(startMs: 500, offsetMs: -2000),
      ).toDomain();

      expect(entry.clipFrom, Duration.zero);
    });

    test('reads when it was saved out of whole seconds', () {
      final entry = VocabEntryDto.fromJson(entryJson(createdAt: 1791547200))
          .toDomain();

      // Local time, not UTC: this is a date the learner reads, and the sidecar
      // sends the instant.
      expect(entry.savedAt.millisecondsSinceEpoch, 1791547200000);
    });

    test('keeps the raw second count it is due at', () {
      final entry = VocabEntryDto.fromJson(entryJson(dueAt: 1791633600))
          .toDomain();

      expect(entry.dueAt, 1791633600);
    });

    test('a word saved without a line has no clip to play', () {
      final entry = VocabEntryDto.fromJson(
        entryJson(startMs: null, endMs: null),
      ).toDomain();

      expect(entry.start, isNull);
      expect(entry.canPlay, isFalse);
    });

    test('a word whose film has moved has no clip either', () {
      final entry = VocabEntryDto.fromJson(entryJson()..['file_exists'] = false)
          .toDomain();

      expect(entry.canPlay, isFalse);
    });

    test('a copied entry keeps everything but the status and the note', () {
      final entry = VocabEntryDto.fromJson(entryJson()).toDomain();
      final known = entry.copyWith(status: 'known', notes: 'for the exam');

      expect(known.status, 'known');
      expect(known.notes, 'for the exam');
      expect(known.sentence, entry.sentence);
      expect(known.start, entry.start);
      expect(known.savedAt, entry.savedAt);
    });
  });

  group('a page of the list', () {
    test('is the entries and how many the filter matches in all', () {
      final page = VocabularyPageDto.fromJson({
        'entries': [entryJson()],
        'total': 312,
      });

      expect(page.entries, hasLength(1));
      // Not the length of the page: this is what the pager and "showing 50 of
      // 312" are drawn from.
      expect(page.total, 312);
    });

    test('is empty and still has a total', () {
      final page = VocabularyPageDto.fromJson({
        'entries': <dynamic>[],
        'total': 0,
      });

      expect(page.entries, isEmpty);
      expect(page.total, 0);
    });
  });

  test('the films to filter by come back with their counts', () {
    final films = VocabularyFilmsDto.fromJson({
      'films': [
        {
          'media_id': 'm1',
          'title': 'one',
          'count': 40,
          'learning': 12,
          'due': 5,
        },
        {'media_id': 'm2', 'title': 'two', 'count': 3, 'learning': 0, 'due': 0},
      ],
    }).films;

    expect(films, [
      (mediaId: 'm1', title: 'one', count: 40, learning: 12, due: 5),
      (mediaId: 'm2', title: 'two', count: 3, learning: 0, due: 0),
    ]);
  });

  test('an export answers how many words went into the file', () {
    expect(ExportResultDto.fromJson(const {'written': 312}).written, 312);
    expect(ExportResultDto.fromJson(const {'written': 0}).written, 0);
  });
}
