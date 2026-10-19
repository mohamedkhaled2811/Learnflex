import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/error/sidecar_exception.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/word_cards/data/word_cards_api_repository.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';
import 'package:mocktail/mocktail.dart';

class FakeSidecar extends Mock implements SidecarClient {}

const key = WordCardKey(sourceId: 3, cueIndex: 12, term: 'Reckless');

const card = WordCard(
  term: 'Reckless',
  lemma: 'reckless',
  type: 'word',
  translation: 'متهور',
);

const wire = {
  'id': 'c12',
  'term': 'Reckless',
  'lemma': 'reckless',
  'type': 'word',
  'translation': 'متهور',
};

void main() {
  late FakeSidecar sidecar;
  late WordCardsApiRepository repository;

  setUp(() {
    sidecar = FakeSidecar();
    repository = WordCardsApiRepository(sidecar);
    when(() => sidecar.send(any(), any(), any())).thenAnswer((_) async => wire);
  });

  test(
    'a card is made for the line and the term as they were written',
    () async {
      final result = await repository.cardFor(key);

      verify(
        () => sidecar.send('POST', '/cards/single', {
          'source_id': 3,
          'cue_index': 12,
          'term': 'Reckless',
        }),
      ).called(1);
      expect(result, Right<Failure, WordCard>(card));
    },
  );

  test(
    'the same word in the same line is one card, whatever the case',
    () async {
      await repository.cardFor(key);
      await repository.cardFor(
        const WordCardKey(sourceId: 3, cueIndex: 12, term: 'reckless'),
      );

      verify(() => sidecar.send('POST', '/cards/single', any())).called(1);
    },
  );

  test(
    'a card already made is answered without asking the model again',
    () async {
      repository.remember(key, card);

      expect(repository.cached(key), card);
      expect(await repository.cardFor(key), Right<Failure, WordCard>(card));
      verifyNever(() => sidecar.send(any(), any(), any()));
    },
  );

  test('asking again sends the rejected translation past the cache and keeps the new card', () async {
    repository.remember(key, card);

    final result = await repository.cardFor(key, rejected: 'متهور');

    verify(
      () => sidecar.send('POST', '/cards/single', {
        'source_id': 3,
        'cue_index': 12,
        'term': 'Reckless',
        'rejected': 'متهور',
      }),
    ).called(1);
    expect(result, Right<Failure, WordCard>(card));
    expect(repository.cached(key), card);
  });

  test('nothing is cached for a word that was never asked for', () {
    expect(repository.cached(key), isNull);
  });

  test('the answer is kept, so the next ask is answered from it', () async {
    await repository.cardFor(key);

    expect(repository.cached(key), card);
  });

  test('a card that could not be made is not remembered', () async {
    when(() => sidecar.send(any(), any(), any()))
        .thenThrow(const SidecarException(503, 'the model is not ready'));

    expect(
      await repository.cardFor(key),
      const Left(ServerFailure(status: 503, message: 'the model is not ready')),
    );
    expect(repository.cached(key), isNull);
  });

  test('forgetting the cards leaves nothing cached', () async {
    await repository.cardFor(key);
    repository.forgetAll();

    expect(repository.cached(key), isNull);
  });
}
