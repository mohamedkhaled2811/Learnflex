import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/review/domain/repositories/review_repository.dart';
import 'package:learnflex/features/vocabulary/domain/entities/film.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';
import 'package:learnflex/features/vocabulary/domain/repositories/vocabulary_repository.dart';
import 'package:learnflex/features/vocabulary/domain/vocabulary_filter.dart';
import 'package:learnflex/features/vocabulary/presentation/cubit/vocabulary_cubit.dart';
import 'package:mocktail/mocktail.dart';

class FakeVocabulary extends Mock implements VocabularyRepository {}

class FakeReview extends Mock implements ReviewRepository {}

VocabEntry word(int id, String term, {String status = 'learning'}) =>
    VocabEntry(
      id: id,
      term: term,
      lemma: term,
      kind: 'word',
      translation: 'متهوّر',
      explanation: 'Doing something dangerous.',
      sentence: 'That was $term, and you know it.',
      status: status,
      fileExists: false,
      savedAt: DateTime(2026, 10, 3),
    );

void main() {
  late FakeVocabulary vocabulary;
  late FakeReview review;
  late VocabularyCubit cubit;

  setUp(() {
    vocabulary = FakeVocabulary();
    review = FakeReview();
    cubit = VocabularyCubit(vocabulary, review);
    registerFallbackValue(const VocabularyFilter());
    when(
      () => vocabulary.search(
        any(),
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
      ),
    ).thenAnswer((_) async => Right((entries: <VocabEntry>[], total: 0)));
    when(
      () => vocabulary.films(),
    ).thenAnswer((_) async => Right(<Film>[]));
    when(() => review.due(limit: any(named: 'limit'))).thenAnswer(
      (_) async => Right((count: 0, entries: <VocabEntry>[])),
    );
  });

  tearDown(() => cubit.close());

  test(
    'the first load brings the list and the counts the header needs',
    () async {
      when(
        () => vocabulary.search(
          any(),
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        ),
      ).thenAnswer(
        (_) async => Right((entries: [word(1, 'reckless')], total: 7)),
      );
      when(() => vocabulary.films()).thenAnswer(
        (_) async => Right([(mediaId: 'm1', title: 'Heat', count: 3, learning: 0, due: 0)]),
      );
      when(() => review.due(limit: any(named: 'limit'))).thenAnswer(
        (_) async => Right((count: 2, entries: <VocabEntry>[])),
      );

      await cubit.load();

      expect(cubit.state.entries.single.term, 'reckless');
      expect(cubit.state.total, 7);
      expect(cubit.state.dueCount, 2);
      expect(cubit.state.films.single.title, 'Heat');
      expect(cubit.state.loading, isFalse);
      expect(cubit.state.error, isNull);
    },
  );

  test('a filter change asks for the first page of the new filter', () async {
    await cubit.filterBy(
      (f) =>
          f.copyWith(query: 'boss', status: 'known', sort: VocabularySort.az),
    );

    verify(
      () => vocabulary.search(
        any(
          that: isA<VocabularyFilter>()
              .having((f) => f.query, 'query', 'boss')
              .having((f) => f.status, 'status', 'known')
              .having((f) => f.sort, 'sort', VocabularySort.az),
        ),
        limit: VocabularyCubit.pageSize,
        offset: 0,
      ),
    ).called(1);
  });

  test('a page that comes back after a newer request never lands', () async {
    final slow = Completer<Result<({List<VocabEntry> entries, int total})>>();
    var call = 0;
    when(
      () => vocabulary.search(
        any(),
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
      ),
    ).thenAnswer((_) {
      call++;
      if (call == 1) return slow.future;
      return Future.value(Right((entries: [word(2, 'bail')], total: 1)));
    });

    final stale = cubit.refresh();
    await cubit.filterBy((f) => f.copyWith(query: 'bail'));
    slow.complete(Right((entries: [word(1, 'reckless')], total: 1)));
    await stale;

    expect(cubit.state.entries.single.term, 'bail');
  });

  test('a refused status goes back to what it was', () async {
    when(
      () => vocabulary.search(
        any(),
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
      ),
    ).thenAnswer(
      (_) async => Right((entries: [word(1, 'reckless')], total: 1)),
    );
    when(
      () => vocabulary.setStatus(
        lemma: any(named: 'lemma'),
        status: any(named: 'status'),
      ),
    ).thenAnswer(
      (_) async => const Left(ServerFailure(status: 500, message: 'no')),
    );

    await cubit.refresh();
    final message = await cubit.setStatus(cubit.state.entries.single, 'known');

    expect(message, 'no');
    expect(cubit.state.entries.single.status, 'learning');
  });

  test('hiding keeps the place the row can come back to', () async {
    when(
      () => vocabulary.search(
        any(),
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
      ),
    ).thenAnswer(
      (_) async => Right((
        entries: [word(1, 'reckless'), word(2, 'bail')],
        total: 2,
      )),
    );
    await cubit.refresh();
    final first = cubit.state.entries.first;

    final at = cubit.hide(first);
    expect(at, 0);
    expect(cubit.state.entries.single.term, 'bail');
    expect(cubit.state.total, 1);

    cubit.unhide(first, at);
    expect(cubit.state.entries.map((e) => e.term), ['reckless', 'bail']);
    expect(cubit.state.total, 2);
  });

  test(
    'a failed delete says why, and the row is the caller to put back',
    () async {
      when(() => vocabulary.delete(any())).thenAnswer(
        (_) async =>
            const Left(ServerFailure(status: 404, message: 'No saved word 1')),
      );

      final message = await cubit.deleteForGood(word(1, 'reckless'));

      expect(message, 'No saved word 1');
    },
  );
}
