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
final seen = SeenEntry(cue(9), 'reckless');
final said = ChatEntry(const ChatMessage.user('what happened?'));
final answered = ChatEntry(const ChatMessage.assistant('She left.'));

void main() {
  group('the tabs read the same stream three ways', () {
    test('the feed takes all of it', () {
      for (final entry in [card, seen, said]) {
        expect(FeedTab.feed.takes(entry), isTrue, reason: '$entry');
      }
    });

    test('Cards takes everything that is not a message', () {
      expect(FeedTab.cards.takes(card), isTrue);
      expect(FeedTab.cards.takes(seen), isTrue);
      expect(FeedTab.cards.takes(said), isFalse);
      expect(FeedTab.cards.takes(answered), isFalse);
    });

    test('Chat takes the messages only', () {
      expect(FeedTab.chat.takes(card), isFalse);
      expect(FeedTab.chat.takes(seen), isFalse);
      expect(FeedTab.chat.takes(said), isTrue);
      expect(FeedTab.chat.takes(answered), isTrue);
    });
  });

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
