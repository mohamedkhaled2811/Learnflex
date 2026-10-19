import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/review/domain/repositories/review_repository.dart';
import 'package:learnflex/features/review/presentation/cubit/review_cubit.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';
import 'package:mocktail/mocktail.dart';

class FakeReview extends Mock implements ReviewRepository {}

VocabEntry word(int id, String term, {String media = 'm1'}) => VocabEntry(
  id: id,
  term: term,
  lemma: term,
  kind: 'word',
  translation: 'متهوّر',
  explanation: 'Doing something dangerous.',
  sentence: 'That was $term, and you know it.',
  status: 'learning',
  mediaId: media,
  fileExists: false,
  savedAt: DateTime(2026, 10, 3),
);

void main() {
  late FakeReview review;
  late ReviewCubit cubit;

  setUp(() {
    review = FakeReview();
    cubit = ReviewCubit(review);
    when(() => review.preview(any()))
        .thenAnswer((_) async => Right({'good': 259200}));
  });

  tearDown(() => cubit.close());

  test('load fills the queue with what is due', () async {
    when(() => review.due(limit: any(named: 'limit'))).thenAnswer(
      (_) async =>
          Right((count: 2, entries: [word(1, 'reckless'), word(2, 'bail')])),
    );

    await cubit.load();

    expect(cubit.state.loading, isFalse);
    expect(cubit.state.current?.term, 'reckless');
    expect(cubit.state.revealed, isFalse);
  });

  test('reveal asks for the intervals to put on the buttons', () async {
    when(() => review.due(limit: any(named: 'limit'))).thenAnswer(
      (_) async => Right((count: 1, entries: [word(1, 'reckless')])),
    );
    await cubit.load();

    await cubit.reveal();

    expect(cubit.state.revealed, isTrue);
    expect(cubit.state.preview['good'], 259200);
  });

  test('a grade moves on and puts the answer away', () async {
    when(() => review.due(limit: any(named: 'limit'))).thenAnswer(
      (_) async =>
          Right((count: 2, entries: [word(1, 'reckless'), word(2, 'bail')])),
    );
    when(() => review.grade(any(), any()))
        .thenAnswer((_) async => const Right('learning'));
    await cubit.load();
    await cubit.reveal();

    expect(await cubit.grade('good'), isNull);

    expect(cubit.state.current?.term, 'bail');
    expect(cubit.state.done, 1);
    expect(cubit.state.revealed, isFalse);
    expect(cubit.state.grading, isFalse);
    verify(() => review.grade(1, 'good')).called(1);
  });

  test('grading the last word asks what is due again', () async {
    var answers = 0;
    when(() => review.due(limit: any(named: 'limit'))).thenAnswer((_) async {
      answers++;
      return Right(
        answers == 1
            ? (count: 1, entries: [word(1, 'reckless')])
            : (count: 0, entries: <VocabEntry>[]),
      );
    });
    when(() => review.grade(any(), any()))
        .thenAnswer((_) async => const Right('learning'));
    await cubit.load();
    await cubit.reveal();

    await cubit.grade('again');

    expect(cubit.state.current, isNull);
    expect(cubit.state.done, 1);
    verify(() => review.due(limit: ReviewCubit.pageSize)).called(2);
  });

  test('a grade that fails keeps the word up and says why', () async {
    when(() => review.due(limit: any(named: 'limit'))).thenAnswer(
      (_) async => Right((count: 1, entries: [word(1, 'reckless')])),
    );
    when(() => review.grade(any(), any())).thenAnswer(
      (_) async => const Left(ServerFailure(status: 500, message: 'no')),
    );
    await cubit.load();
    await cubit.reveal();

    expect(await cubit.grade('good'), 'no');
    expect(cubit.state.current?.term, 'reckless');
    expect(cubit.state.done, 0);
    expect(cubit.state.grading, isFalse);
  });

  test('a grade before the answer was shown is ignored', () async {
    when(() => review.due(limit: any(named: 'limit'))).thenAnswer(
      (_) async => Right((count: 1, entries: [word(1, 'reckless')])),
    );
    await cubit.load();

    expect(await cubit.grade('good'), isNull);

    verifyNever(() => review.grade(any(), any()));
  });

  test(
    'a picked word is the one reviewed, and a graded one is not picked',
    () async {
      when(() => review.due(limit: any(named: 'limit'))).thenAnswer(
        (_) async => Right((
          count: 3,
          entries: [word(1, 'reckless'), word(2, 'bail'), word(3, 'heard')],
        )),
      );
      when(() => review.grade(any(), any()))
          .thenAnswer((_) async => const Right('learning'));
      await cubit.load();

      cubit.select(2);
      await cubit.reveal();
      await cubit.grade('good');

      // Back round to the first word not yet graded.
      expect(cubit.state.current?.term, 'reckless');
      cubit.select(2);
      expect(cubit.state.current?.term, 'reckless');
    },
  );

  test('stepping films lands on the next film still to grade', () async {
    when(() => review.due(limit: any(named: 'limit'))).thenAnswer(
      (_) async => Right((
        count: 3,
        entries: [
          word(1, 'reckless'),
          word(2, 'bail', media: 'm2'),
          word(3, 'heard', media: 'm2'),
        ],
      )),
    );
    await cubit.load();

    cubit.stepFilm(1);
    expect(cubit.state.current?.term, 'bail');
    expect(cubit.state.filmAt(cubit.state.position), (start: 1, end: 2));
    cubit.stepFilm(1);
    expect(cubit.state.current?.term, 'bail');
    cubit.stepFilm(-1);
    expect(cubit.state.current?.term, 'reckless');
  });

  test(
    "a film's session ends when its words are graded, and counts the known",
    () async {
      when(() => review.film('m1', limit: any(named: 'limit'))).thenAnswer(
        (_) async => Right((count: 1, entries: [word(1, 'reckless')])),
      );
      when(() => review.grade(any(), any()))
          .thenAnswer((_) async => const Right('known'));
      await cubit.load(film: 'm1');
      await cubit.reveal();

      await cubit.grade('easy');

      expect(cubit.state.current, isNull);
      expect(cubit.state.known, 1);
      verifyNever(() => review.due(limit: any(named: 'limit')));
    },
  );
}
