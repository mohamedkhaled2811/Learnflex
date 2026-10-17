import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/review/data/review_dto.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';

Map<String, dynamic> entryJson(int id) => {
  'id': id,
  'term': 'reckless',
  'lemma': 'reckless',
  'kind': 'word',
  'translation': 'متهور',
  'explanation': 'Not caring.',
  'sentence': 'He was reckless with it.',
  'status': 'learning',
  'file_exists': true,
  'created_at': 1791547200,
};

void main() {
  group('the queue that is due', () {
    test('is the entries and how many are due in all', () {
      final due = DueReviewsDto.fromJson({
        'due_count': 12,
        'entries': [entryJson(1), entryJson(2)],
      });

      expect(due.entries, hasLength(2));
      // Not the length of the page: the sidecar answers with the whole queue
      // and the app asks for a slice of it.
      expect(due.count, 12);
      expect(due.entries.first, isA<VocabEntry>());
      expect(due.entries.first.id, 1);
    });

    test('is empty when nothing is due', () {
      final due = DueReviewsDto.fromJson(const {
        'due_count': 0,
        'entries': <dynamic>[],
      });

      expect(due.entries, isEmpty);
      expect(due.count, 0);
    });
  });

  test('one film is its words and how many there are in all', () {
    final film = FilmReviewsDto.fromJson({
      'total': 9,
      'entries': [
        {...entryJson(1), 'media_id': 'm1'},
      ],
    });

    expect(film.count, 9);
    expect(film.entries.single.mediaId, 'm1');
  });

  group('what a grade would do to a card', () {
    test('is seconds until due, for each of the four grades', () {
      final preview = ReviewPreviewDto.fromJson(const {
        'again': 60,
        'hard': 600,
        'good': 259200,
        'easy': 1209600,
      });

      expect(preview.secondsUntilDue('again'), 60);
      expect(preview.secondsUntilDue('hard'), 600);
      expect(preview.secondsUntilDue('good'), 259200);
      expect(preview.secondsUntilDue('easy'), 1209600);
    });

    test('is nothing for a grade the sidecar did not answer for', () {
      final preview = ReviewPreviewDto.fromJson(const {'good': 259200});

      expect(preview.secondsUntilDue('easy'), isNull);
      expect(preview.intervals, {'good': 259200});
    });

    test(
      'a count the sidecar did not send as a number fails, and is not dropped',
      () {
        // Before the DTO this value was skipped, and the button was drawn with
        // the keyboard shortcut instead of an interval — the learner is told a
        // card is due in four weeks and is shown nothing about it.
        expect(
          () => ReviewPreviewDto.fromJson(const {'easy': 'four weeks'}),
          throwsA(isA<TypeError>()),
        );
      },
    );

    test('an empty answer is an empty set of intervals, not a failure', () {
      final preview = ReviewPreviewDto.fromJson(const {});

      expect(preview.intervals, isEmpty);
      expect(preview.secondsUntilDue('good'), isNull);
    });
  });
}
