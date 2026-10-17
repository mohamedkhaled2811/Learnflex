import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/word_cards/domain/entities/deck.dart';

void main() {
  group('a deck status', () {
    test('round-trips every name the sidecar stores', () {
      for (final status in DeckStatus.values) {
        // `starting` is the app's own value before anything has answered, so
        // there is no name the sidecar would send for it.
        if (status == DeckStatus.starting) continue;
        expect(DeckStatus.fromWire(status.wire), status);
      }
    });

    test('reads a name the app does not write as a deck at its quiz', () {
      expect(DeckStatus.fromWire('nope'), DeckStatus.quiz);
      expect(DeckStatus.fromWire(null), DeckStatus.quiz);
    });

    test('is finished once it has stopped, whichever way', () {
      expect(DeckStatus.done.finished, isTrue);
      expect(DeckStatus.failed.finished, isTrue);
      expect(DeckStatus.cancelled.finished, isTrue);
      expect(DeckStatus.quiz.finished, isFalse);
      expect(DeckStatus.translating.finished, isFalse);
    });

    test('is preparing while cards are still being found', () {
      expect(DeckStatus.starting.isPreparing, isTrue);
      expect(DeckStatus.preparing.isPreparing, isTrue);
      expect(DeckStatus.quiz.isPreparing, isFalse);
      expect(DeckStatus.translating.isPreparing, isFalse);
    });
  });

  group('a deck start', () {
    test('says whether to listen before asking for anything', () {
      expect(
        const DeckStart(deckId: 1, status: DeckStatus.preparing).isPreparing,
        isTrue,
      );
      expect(
        const DeckStart(deckId: 1, status: DeckStatus.done).isPreparing,
        isFalse,
      );
    });
  });

  group('a deck event', () {
    test('three kinds, told apart by what is on the line', () {
      expect(const DeckProgress(0.5), isA<DeckProgress>());
      expect(const DeckCardsSaved([]), isA<DeckCardsSaved>());
      expect(const DeckStatusChanged(), isA<DeckStatusChanged>());
    });
  });

  group('a comprehension', () {
    test('holds the sidecar count and the rare words it counted', () {
      const c = Comprehension(total: 120, rare: {'reckless': 3});

      expect(c.total, 120);
      expect(c.rare['reckless'], 3);
    });
  });
}
