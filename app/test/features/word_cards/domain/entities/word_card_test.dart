import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';

void main() {
  group('the tags a card is drawn with', () {
    test('say the kind, the register and the level', () {
      const card = WordCard(
        term: 'pulled it off',
        lemma: 'pull',
        type: 'phrasal_verb',
        register: 'informal',
        difficulty: 'B2',
      );

      expect(card.tags, ['phrasal_verb', 'informal', 'B2']);
    });

    test('leave out a plain word and a neutral register', () {
      const card = WordCard(
        term: 'reckless',
        lemma: 'reckless',
        type: 'word',
        register: 'neutral',
      );

      expect(card.tags, isEmpty);
    });

    test('leave out what the card does not carry', () {
      const card = WordCard(term: 'reckless', lemma: 'reckless', type: 'word');

      expect(card.tags, isEmpty);
    });
  });

  test(
    'a term of more than one word is an expression, a plain word is not',
    () {
      expect(
        const WordCard(term: 'a', lemma: 'a', type: 'word').expression,
        isFalse,
      );
      expect(
        const WordCard(
          term: 'pulled it off',
          lemma: 'pull',
          type: 'phrasal_verb',
        ).expression,
        isTrue,
      );
    },
  );

  group('what one card is cached under', () {
    test(
      'is the same word in the same line whatever case it was written in',
      () {
        expect(
          const WordCardKey(sourceId: 3, cueIndex: 12, term: 'Reckless'),
          const WordCardKey(sourceId: 3, cueIndex: 12, term: 'reckless'),
        );
      },
    );

    test('differs by the source, the line and the word', () {
      const key = WordCardKey(sourceId: 3, cueIndex: 12, term: 'reckless');

      expect(
        key,
        isNot(const WordCardKey(sourceId: 4, cueIndex: 12, term: 'reckless')),
      );
      expect(
        key,
        isNot(const WordCardKey(sourceId: 3, cueIndex: 13, term: 'reckless')),
      );
      expect(
        key,
        isNot(const WordCardKey(sourceId: 3, cueIndex: 12, term: 'careless')),
      );
    });

    test(
      'keeps the term as it was written, which is what the card is made for',
      () {
        expect(
          const WordCardKey(sourceId: 3, cueIndex: 12, term: 'Reckless').term,
          'Reckless',
        );
      },
    );
  });

  test('a card copied with a new status keeps everything else', () {
    const card = WordCard(
      id: 7,
      term: 'reckless',
      lemma: 'reckless',
      type: 'word',
      firstCueIndex: 12,
      translation: 'متهور',
      status: WordStatus.unknown,
      occurrences: [WordCardOccurrence(12, Duration(seconds: 24))],
    );

    final known = card.copyWith(status: WordStatus.known);

    expect(known.status, WordStatus.known);
    expect(known.id, 7);
    expect(known.firstCueIndex, 12);
    expect(known.translation, 'متهور');
    expect(known.occurrences, card.occurrences);
  });

  group('a word status', () {
    test('round-trips every name the sidecar stores', () {
      for (final status in WordStatus.values) {
        expect(WordStatus.fromWire(status.wire), status);
      }
    });

    test('reads a name the app does not write as unknown', () {
      expect(WordStatus.fromWire('nope'), WordStatus.unknown);
    });

    test('is absent, not unknown, when the sidecar said nothing', () {
      // A card the sidecar has not answered about yet is unanswered, which is
      // not the same as answered "I don't know this".
      expect(
        const WordCard(term: 'a', lemma: 'a', type: 'word').status,
        isNull,
      );
    });
  });
}
