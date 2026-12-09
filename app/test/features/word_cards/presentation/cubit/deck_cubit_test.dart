import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/error/sidecar_exception.dart';
import 'package:learnflex/features/word_cards/domain/entities/deck.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';
import 'package:learnflex/features/word_cards/domain/repositories/deck_repository.dart';
import 'package:learnflex/features/word_cards/presentation/cubit/deck_cubit.dart';
import 'package:mocktail/mocktail.dart';

class FakeDeck extends Mock implements DeckRepository {}

WordCard card(
  int id,
  String lemma, {
  int? line,
  bool translated = true,
  WordStatus? status,
}) => WordCard(
  id: id,
  term: lemma,
  lemma: lemma,
  type: 'word',
  firstCueIndex: line,
  translated: translated,
  status: status,
);

void main() {
  late FakeDeck deck;
  late StreamController<Result<DeckEvent>> events;
  late DeckCubit cubit;

  setUpAll(() => registerFallbackValue(WordStatus.unknown));

  setUp(() {
    deck = FakeDeck();
    events = StreamController<Result<DeckEvent>>.broadcast();
    when(() => deck.start(any())).thenAnswer(
      (_) async =>
          const Right(DeckStart(deckId: 7, status: DeckStatus.preparing)),
    );
    when(() => deck.snapshot(any())).thenAnswer(
      (_) async => const Right(
        DeckSnapshot(status: DeckStatus.quiz, progress: 1, cards: []),
      ),
    );
    when(() => deck.events(any())).thenAnswer((_) => events.stream);
    when(() => deck.translate(any()))
        .thenAnswer((_) async => const Right(unit));
    when(() => deck.cancel(any())).thenAnswer((_) async => const Right(unit));
    when(() => deck.answer(any(), any()))
        .thenAnswer((_) async => const Right(unit));
    cubit = DeckCubit(deck, sourceId: 3);
  });

  tearDown(() async {
    await cubit.close();
    // Closing the cubit cancelled the subscription, so the controller has no
    // listener left and its own close would never complete.
    unawaited(events.close());
  });

  group('start', () {
    test('takes the deck the sidecar named and reads it', () async {
      await cubit.start();

      expect(cubit.state.deckId, 7);
      expect(cubit.state.status, DeckStatus.quiz);
      verify(() => deck.start(3)).called(1);
      verify(() => deck.snapshot(7)).called(1);
    });

    test('listens while cards are still being found', () async {
      await cubit.start();

      verify(() => deck.events(7)).called(1);
    });

    test('a deck that is already answered is not listened to', () async {
      when(() => deck.start(any())).thenAnswer(
        (_) async => const Right(DeckStart(deckId: 7, status: DeckStatus.done)),
      );

      await cubit.start();

      verifyNever(() => deck.events(any()));
    });

    test('a start that fails stops the deck and says why', () async {
      when(() => deck.start(any())).thenAnswer(
        (_) async => const Left(ServerFailure(status: 500, message: 'no deck')),
      );

      await cubit.start();

      expect(cubit.state.status, DeckStatus.failed);
      expect(cubit.state.error, 'no deck');
      expect(cubit.state.deckId, isNull);
    });
  });

  group('a card batch', () {
    test('adds the cards and re-reads for the counts', () async {
      await cubit.start();

      events.add(Right(DeckCardsSaved([card(1, 'reckless', line: 12)])));
      await pumpEventQueue();

      expect(cubit.state.cards, hasLength(1));
      // No comprehension yet, so a re-read is asked for.
      verify(() => deck.snapshot(7)).called(2);
    });

    test(
      'folds the new cards in and keeps them in the deck\'s order',
      () async {
        await cubit.start();

        events.add(
          Right(
            DeckCardsSaved([
              card(2, 'serendipity', line: 30),
              card(1, 'reckless', line: 12),
            ]),
          ),
        );
        await pumpEventQueue();

        expect(cubit.state.cards.map((c) => c.lemma), [
          'reckless',
          'serendipity',
        ]);
      },
    );

    test(
      'a translated copy replaces the untranslated one it follows',
      () async {
        await cubit.start();
        events.add(
          Right(
            DeckCardsSaved([card(1, 'reckless', line: 12, translated: false)]),
          ),
        );
        await pumpEventQueue();
        events.add(Right(DeckCardsSaved([card(1, 'reckless', line: 12)])));
        await pumpEventQueue();

        expect(cubit.state.cards, hasLength(1));
        expect(cubit.state.cards.single.translated, isTrue);
      },
    );

    test(
      'an answer already given is not overwritten by a stale card',
      () async {
        await cubit.start();
        events.add(Right(DeckCardsSaved([card(1, 'reckless', line: 12)])));
        await pumpEventQueue();
        await cubit.answer('reckless', WordStatus.known);

        // The card comes back still carrying what it had before the answer.
        events.add(
          Right(
            DeckCardsSaved([
              card(1, 'reckless', line: 12, status: WordStatus.unknown),
            ]),
          ),
        );
        await pumpEventQueue();

        expect(cubit.state.isKnown('reckless'), isTrue);
      },
    );
  });

  group('progress', () {
    test('moves the bar', () async {
      await cubit.start();

      events.add(const Right(DeckProgress(0.4)));
      await pumpEventQueue();

      expect(cubit.state.progress, 0.4);
    });
  });

  group('a stream that breaks', () {
    test('stops the deck and says why', () async {
      await cubit.start();

      events.addError(const SidecarException(503, 'the sidecar went away'));
      await pumpEventQueue();

      expect(cubit.state.status, DeckStatus.failed);
      expect(cubit.state.error, contains('the sidecar went away'));
    });
  });

  group('answer', () {
    test('stands at once and is saved', () async {
      await cubit.answer('reckless', WordStatus.known);

      expect(cubit.state.isKnown('reckless'), isTrue);
      verify(() => deck.answer('reckless', WordStatus.known)).called(1);
    });

    test('takes the card out of the quiz', () async {
      await cubit.start();
      events.add(Right(DeckCardsSaved([card(1, 'reckless', line: 12)])));
      await pumpEventQueue();
      expect(cubit.state.unanswered, hasLength(1));

      await cubit.answer('reckless', WordStatus.known);

      expect(cubit.state.unanswered, isEmpty);
      expect(cubit.state.shown, isEmpty);
    });

    test('a save that fails leaves the answer standing', () async {
      when(() => deck.answer(any(), any())).thenAnswer(
        (_) async => const Left(ServerFailure(status: 500, message: 'nope')),
      );

      await cubit.answer('reckless', WordStatus.known);

      expect(cubit.state.isKnown('reckless'), isTrue);
    });
  });

  group('translate', () {
    test('asks for the translation, then listens and reads again', () async {
      await cubit.start();

      await cubit.translate();

      verify(() => deck.translate(7)).called(1);
      verify(() => deck.snapshot(7)).called(2);

      // It is listening again: what the deck says next still arrives.
      events.add(const Right(DeckProgress(0.9)));
      await pumpEventQueue();
      expect(cubit.state.progress, 0.9);
    });

    test('says it is translating while the deck is being asked', () async {
      await cubit.start();
      final gate = Completer<Result<Unit>>();
      when(() => deck.translate(any())).thenAnswer((_) => gate.future);

      final running = cubit.translate();
      await pumpEventQueue();

      expect(cubit.state.status, DeckStatus.translating);

      gate.complete(Right(unit));
      await running;
    });

    test('does nothing before there is a deck', () async {
      await cubit.translate();

      verifyNever(() => deck.translate(any()));
    });

    test(
      'closing while the listen is being dropped stops the translate',
      () async {
        final gate = Completer<void>();
        final controlled = StreamController<Result<DeckEvent>>(
          onCancel: () => gate.future,
        );
        when(() => deck.events(any())).thenAnswer((_) => controlled.stream);
        await cubit.start();

        final running = cubit.translate();
        await pumpEventQueue();
        await cubit.close();
        gate.complete();
        await running;

        verifyNever(() => deck.translate(any()));
        unawaited(controlled.close());
      },
    );

    test('a translate that fails stops the deck and says why', () async {
      await cubit.start();
      when(() => deck.translate(any())).thenAnswer(
        (_) async => const Left(ServerFailure(status: 500, message: 'no')),
      );

      await cubit.translate();

      expect(cubit.state.status, DeckStatus.failed);
      expect(cubit.state.error, 'no');
    });
  });

  group('close', () {
    test('stops the job while the deck is still running', () async {
      await cubit.start();

      await cubit.close();

      verify(() => deck.cancel(7)).called(1);
    });

    test('leaves a finished deck alone', () async {
      await cubit.start();
      when(() => deck.snapshot(any())).thenAnswer(
        (_) async =>
            const Right(DeckSnapshot(status: DeckStatus.done, progress: 1)),
      );
      await cubit.translate();

      await cubit.close();

      verifyNever(() => deck.cancel(any()));
    });
  });

  group('the comprehension estimate', () {
    test('is nothing before the words step is saved', () async {
      await cubit.start();

      expect(cubit.state.comprehensionEstimate, isNull);
    });

    test(
      'counts a rare word against the learner until they say otherwise',
      () async {
        when(() => deck.snapshot(any())).thenAnswer(
          (_) async => const Right(
            DeckSnapshot(
              status: DeckStatus.quiz,
              progress: 1,
              comprehension: Comprehension(total: 100, rare: {'reckless': 30}),
            ),
          ),
        );

        await cubit.start();

        expect(cubit.state.comprehensionEstimate, 0.7);
      },
    );

    test('a word the learner knows is counted for them', () async {
      when(() => deck.snapshot(any())).thenAnswer(
        (_) async => const Right(
          DeckSnapshot(
            status: DeckStatus.quiz,
            progress: 1,
            comprehension: Comprehension(total: 100, rare: {'reckless': 30}),
          ),
        ),
      );
      await cubit.start();

      await cubit.answer('reckless', WordStatus.known);

      expect(cubit.state.comprehensionEstimate, 1);
    });

    test('is kept when a re-read comes back without the counts', () async {
      when(() => deck.snapshot(any())).thenAnswer(
        (_) async => const Right(
          DeckSnapshot(
            status: DeckStatus.quiz,
            progress: 1,
            comprehension: Comprehension(total: 100, rare: {'reckless': 30}),
          ),
        ),
      );
      await cubit.start();
      expect(cubit.state.comprehensionEstimate, 0.7);

      when(() => deck.snapshot(any())).thenAnswer(
        (_) async =>
            const Right(DeckSnapshot(status: DeckStatus.done, progress: 1)),
      );
      events.add(const Right(DeckStatusChanged()));
      await pumpEventQueue();

      expect(cubit.state.comprehensionEstimate, 0.7);
    });
  });
}
