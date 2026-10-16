import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';

void main() {
  group('a card made on demand', () {
    final json = {
      'id': 'c12',
      'term': 'pulled it off',
      'lemma': 'pull',
      'type': 'phrasal_verb',
      'translation': 'نجحت',
      'meaning_in_context': 'They did it.',
      'explanation': 'Succeeded.',
      'example': 'She pulled it off.',
      'ipa': 'ˈpʊld',
      'register': 'informal',
      'difficulty': 'B2',
      'saved': true,
    };

    test('reads what the sidecar sends and nothing it does not', () {
      final card = WordCard.fromJson(json);

      expect(card.term, 'pulled it off');
      expect(card.lemma, 'pull');
      expect(card.type, 'phrasal_verb');
      expect(card.translation, 'نجحت');
      expect(card.meaningInContext, 'They did it.');
      expect(card.explanation, 'Succeeded.');
      expect(card.example, 'She pulled it off.');
      expect(card.ipa, 'ˈpʊld');
      expect(card.register, 'informal');
      expect(card.difficulty, 'B2');
      expect(card.saved, isTrue);
      expect(card.occurrences, isEmpty);
    });

    test(
      'has no deck id and no deck line: it belongs to the one it was made for',
      () {
        final card = WordCard.fromJson(json);

        expect(card.id, isNull);
        expect(card.firstCueIndex, isNull);
      },
    );

    test('is translated by definition — asking for it is what made it', () {
      expect(WordCard.fromJson(json).translated, isTrue);
    });

    test('a lemma the card does not carry is the term itself', () {
      final card = WordCard.fromJson(const {
        'term': 'Reckless',
        'type': 'word',
      });

      expect(card.lemma, 'Reckless');
      expect(card.type, 'word');
    });

    test('comes back the way it went out', () {
      expect(
        WordCard.fromJson(WordCard.fromJson(json).toJson()),
        WordCard.fromJson(json),
      );
    });
  });

  group('a deck card', () {
    final json = {
      'id': 7,
      'term': 'reckless',
      'lemma': 'reckless',
      'type': 'word',
      'first_cue_idx': 12,
      'translated': false,
      'status': 'unknown',
      'saved': false,
      'occurrences': [
        {'cue_idx': 12, 'start_ms': 24000},
        {'cue_idx': 90, 'start_ms': 180000},
      ],
    };

    test('carries the lines it is heard in', () {
      final card = WordCard.fromJson(json);

      expect(card.id, 7);
      expect(card.firstCueIndex, 12);
      expect(card.translated, isFalse);
      expect(card.status, 'unknown');
      expect(card.occurrences, [
        const WordCardOccurrence(12, Duration(seconds: 24)),
        const WordCardOccurrence(90, Duration(seconds: 180)),
      ]);
    });

    test('knows which of those lines it is heard in', () {
      final card = WordCard.fromJson(json);

      expect(card.occursIn(90), isTrue);
      expect(card.occursIn(13), isFalse);
    });

    test('comes back the way it went out', () {
      expect(
        WordCard.fromJson(WordCard.fromJson(json).toJson()),
        WordCard.fromJson(json),
      );
    });
  });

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
}
