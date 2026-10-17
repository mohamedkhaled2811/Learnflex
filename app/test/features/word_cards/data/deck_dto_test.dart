import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/word_cards/data/deck_dto.dart';
import 'package:learnflex/features/word_cards/domain/entities/deck.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';

Map<String, dynamic> cardJson(int id, String term) => {
  'id': id,
  'term': term,
  'lemma': term,
  'type': 'word',
  'first_cue_idx': id,
};

void main() {
  group('a deck that has been started', () {
    test('is the deck\'s id and where it has got to', () {
      final deck = DeckStartedDto.fromJson(const {
        'deck_id': 7,
        'status': 'preparing',
      });

      expect(deck.deckId, 7);
      expect(deck.status, 'preparing');
    });

    test('is only still preparing while the words are being found', () {
      bool isPreparing(String status) =>
          DeckStartedDto.fromJson({
            'deck_id': 1,
            'status': status,
          }).toDomain().isPreparing;

      expect(isPreparing('preparing'), isTrue);
      // Everything else is already answered, so the cards can be asked for at once.
      for (final status in ['quiz', 'translating', 'done', 'failed']) {
        expect(isPreparing(status), isFalse, reason: status);
      }
    });

    test('reads the status as the value it names', () {
      expect(
        DeckStartedDto.fromJson(const {
          'deck_id': 1,
          'status': 'translating',
        }).toDomain().status,
        DeckStatus.translating,
      );
    });
  });

  group('the cards of a deck', () {
    test('carry the status, the progress and the cards themselves', () {
      final deck = DeckCardsDto.fromJson({
        'status': 'quiz',
        'progress': 0.25,
        'cards': [cardJson(1, 'reckless'), cardJson(2, 'serendipity')],
        'comprehension': null,
      });

      expect(deck.status, 'quiz');
      expect(deck.progress, 0.25);
      expect(deck.cards, hasLength(2));
      expect(deck.cards.first.id, 1);
      expect(deck.cards.last.term, 'serendipity');
      expect(deck.cards.last.firstCueIndex, 2);
      expect(deck.comprehension, isNull);
    });

    test('a progress sent as a whole number is still a share', () {
      expect(
        DeckCardsDto.fromJson(const {
          'status': 'done',
          'progress': 1,
          'cards': <dynamic>[],
        }).progress,
        1.0,
      );
    });

    test('have no comprehension to report before the words step is saved', () {
      final deck = DeckCardsDto.fromJson(const {
        'status': 'preparing',
        'progress': 0,
        'cards': <dynamic>[],
      });

      expect(deck.comprehension, isNull);
    });

    test('come with the counts the estimate is made from', () {
      final deck = DeckCardsDto.fromJson({
        'status': 'quiz',
        'progress': 1,
        'cards': <dynamic>[],
        'comprehension': {
          'total': 8,
          'unknown': {'reckless': 3, 'serendipity': 1},
        },
      });

      expect(deck.comprehension!.total, 8);
      expect(deck.comprehension!.unknown, {'reckless': 3, 'serendipity': 1});
    });
  });

  group('one event of a deck', () {
    test('says how far the running step has got', () {
      expect(
        DeckEventDto.fromJson(const {
          'type': 'progress',
          'step': 'prepare',
          'progress': 0.5,
        }),
        isA<DeckProgressEventDto>()
            .having((e) => e.progress, 'progress', 0.5),
      );
    });

    test('carries the cards the sidecar saved since the last batch', () {
      expect(
        DeckEventDto.fromJson({
          'type': 'cards',
          'cards': [cardJson(3, 'ruthless')],
        }),
        isA<DeckBatchEventDto>()
            .having((e) => e.cards, 'cards', [
              isA<WordCard>().having((c) => c.term, 'term', 'ruthless'),
            ]),
      );
    });

    test('ends with where the deck got to, and why when it stopped badly', () {
      final done = DeckEventDto.fromJson(const {
        'type': 'status',
        'status': 'done',
      });
      final failed = DeckEventDto.fromJson(const {
        'type': 'status',
        'status': 'failed',
        'error': 'the model is not ready',
      });

      expect(
        done,
        isA<DeckStatusEventDto>()
            .having((e) => e.status, 'status', 'done')
            .having((e) => e.error, 'error', isNull),
      );
      expect(
        failed,
        isA<DeckStatusEventDto>()
            .having((e) => e.error, 'error', 'the model is not ready'),
      );
    });

    test(
      'is read as a status when the sidecar sends a kind this app does not know',
      () {
        // The screen reloads on a status and draws nothing from it, so an event
        // the sidecar grows is harmless rather than a crash.
        expect(
          DeckEventDto.fromJson(const {'type': 'elephants', 'progress': 1}),
          isA<DeckStatusEventDto>().having((e) => e.status, 'status', isNull),
        );
      },
    );

    test('an idle deck opens its stream with a status of its own', () {
      final event = DeckEventDto.fromJson(const {
        'type': 'status',
        'status': 'quiz',
        'progress': 1,
      });

      expect(event, isA<DeckStatusEventDto>());
      expect((event as DeckStatusEventDto).status, 'quiz');
    });
  });
}