import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/word_cards/data/word_card_dto.dart';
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
      final card = WordCardDto.fromJson(json).toDomain();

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
        final card = WordCardDto.fromJson(json).toDomain();

        expect(card.id, isNull);
        expect(card.firstCueIndex, isNull);
      },
    );

    test('is translated by definition — asking for it is what made it', () {
      expect(WordCardDto.fromJson(json).translated, isTrue);
    });

    test('a lemma the card does not carry is the term itself', () {
      final dto = WordCardDto.fromJson(const {
        'term': 'Reckless',
        'type': 'word',
      });

      expect(dto.lemma, 'Reckless');
      expect(dto.type, 'word');
      expect(dto.toDomain().lemma, 'Reckless');
    });

    test('a card that names no kind of term is a plain word', () {
      expect(WordCardDto.fromJson(const {'term': 'Reckless'}).type, 'word');
    });

    test('comes back the way it went out', () {
      final dto = WordCardDto.fromJson(json);

      expect(
        WordCardDto.fromJson(dto.toJson()).toDomain(),
        dto.toDomain(),
      );
    });

    test('the entity goes out the same way it came in', () {
      final card = WordCardDto.fromJson(json).toDomain();

      expect(
        WordCardDto.fromJson(WordCardDto.fromDomain(card).toJson()).toDomain(),
        card,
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
      final card = WordCardDto.fromJson(json).toDomain();

      expect(card.id, 7);
      expect(card.firstCueIndex, 12);
      expect(card.translated, isFalse);
      expect(card.status, WordStatus.unknown);
      expect(card.occurrences, [
        const WordCardOccurrence(12, Duration(seconds: 24)),
        const WordCardOccurrence(90, Duration(seconds: 180)),
      ]);
    });

    test('knows which of those lines it is heard in', () {
      final card = WordCardDto.fromJson(json).toDomain();

      expect(card.occursIn(90), isTrue);
      expect(card.occursIn(13), isFalse);
    });

    test('comes back the way it went out', () {
      final dto = WordCardDto.fromJson(json);

      expect(
        WordCardDto.fromJson(dto.toJson()).toDomain(),
        dto.toDomain(),
      );
    });
  });

  test('the milliseconds of the wire become the duration of a player', () {
    const dto = WordCardOccurrenceDto(cueIdx: 3, startMs: 1500);

    expect(dto.toDomain(), const WordCardOccurrence(3, Duration(milliseconds: 1500)));
    expect(
      WordCardOccurrenceDto.fromDomain(dto.toDomain()).toDomain(),
      dto.toDomain(),
    );
  });
}