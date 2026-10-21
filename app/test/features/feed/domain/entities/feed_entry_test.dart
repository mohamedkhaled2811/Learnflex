import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/chat/domain/entities/chat_message.dart';
import 'package:learnflex/features/feed/domain/entities/feed_entry.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';

Cue cue(int index) => Cue(
  index,
  Duration(milliseconds: index * 1000),
  Duration(milliseconds: index * 1000 + 900),
  'line $index',
);

final card = CardEntry(cue: cue(3), word: 'reckless');

void main() {
  test('a card entry keeps its card, its error and its saved flag apart', () {
    final made = card.copyWith(card: null, error: 'no such line');

    expect(made.card, isNull);
    expect(made.error, 'no such line');
    expect(made.cue, card.cue);
    expect(made.word, card.word);

    expect(card.copyWith(error: null).error, isNull);
    expect(card.copyWith(saved: true).saved, isTrue);
  });

  test('an answer keeps its role when the text is written into it', () {
    final streaming = ChatEntry(
      const ChatMessage.assistant(''),
      streaming: true,
    );
    final written = streaming.copyWith(text: 'She left.');

    expect(written.message.role, ChatRole.assistant);
    expect(written.message.text, 'She left.');
    expect(written.streaming, isTrue);

    final done = written.copyWith(streaming: false);
    expect(done.message.text, 'She left.');
    expect(done.streaming, isFalse);
    expect(done.error, isNull);

    expect(
      written.copyWith(error: 'the model gave up').error,
      'the model gave up',
    );
  });

  test(
    'an entry is its line, its word, its card and what has happened to it',
    () {
      final key = WordCardKey(sourceId: 3, cueIndex: 3, term: 'reckless');
      final keyed = CardEntry(cue: cue(3), word: 'reckless', key: key);

      expect(keyed.cue, card.cue);
      expect(keyed.word, card.word);
      expect(keyed.card, card.card);
      expect(CardEntry(cue: cue(4), word: 'reckless', key: key), isNot(keyed));
      expect(keyed.copyWith(saved: true), isNot(keyed));
    },
  );
}
