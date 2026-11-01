import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/chat/domain/entities/ask_about.dart';
import 'package:learnflex/features/chat/domain/entities/chat_message.dart';
import 'package:learnflex/features/feed/domain/entities/feed_entry.dart';
import 'package:learnflex/features/feed/presentation/cubit/feed_cubit.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/word_ref.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';
import 'package:learnflex/features/word_cards/domain/repositories/word_card_repository.dart';
import 'package:mocktail/mocktail.dart';

class FakeCards extends Mock implements WordCardRepository {}

Cue cue(int index) => Cue(
  index,
  Duration(milliseconds: index * 1000),
  Duration(milliseconds: index * 1000 + 900),
  'line $index',
);

const reckless = WordCard(
  id: 7,
  firstCueIndex: 3,
  term: 'reckless',
  lemma: 'reckless',
  type: 'word',
  translation: 'متهور',
  occurrences: [
    WordCardOccurrence(3, Duration(seconds: 3)),
    WordCardOccurrence(9, Duration(seconds: 9)),
  ],
);

const pulled = WordCard(
  id: 8,
  firstCueIndex: 3,
  term: 'pulled it off',
  lemma: 'pull',
  type: 'phrasal_verb',
  occurrences: [WordCardOccurrence(3, Duration(seconds: 3))],
);

void main() {
  late FakeCards cards;
  late FeedCubit cubit;

  const key = WordCardKey(sourceId: 5, cueIndex: 3, term: 'Reckless');
  const recklessIn = AskAbout(words: 'Reckless', line: 'line 3');

  setUpAll(() => registerFallbackValue(key));

  setUp(() {
    cards = FakeCards();
    cubit = FeedCubit(cards);
    when(() => cards.cached(any())).thenReturn(null);
    when(() => cards.cardFor(any()))
        .thenAnswer((_) async => const Right(reckless));
  });

  tearDown(() => cubit.close());

  List<FeedEntry> entries() => cubit.state.entries;
  CardEntry onlyCard() => entries().single as CardEntry;

  group('posting a card', () {
    test('goes into the feed with the word it was asked for', () {
      cubit.postCard(cue(3), 'Reckless', sourceId: 5);

      expect(onlyCard().cue, cue(3));
      expect(onlyCard().word, 'Reckless');
      expect(onlyCard().key, key);
      expect(onlyCard().card, isNull);
    });

    test('brings the panel forward', () {
      cubit.togglePanel();
      cubit.postCard(cue(3), 'reckless', sourceId: 5);

      expect(cubit.state.panelOpen, isTrue);
    });

    test('is written into once the card arrives', () async {
      cubit.postCard(cue(3), 'Reckless', sourceId: 5);
      await pumpEventQueue();

      expect(onlyCard().card, reckless);
      expect(onlyCard().error, isNull);
      verify(() => cards.cardFor(key)).called(1);
    });

    test('is not asked for again when one was made before', () async {
      when(() => cards.cached(any())).thenReturn(reckless);
      cubit.postCard(cue(3), 'reckless', sourceId: 5);
      await pumpEventQueue();

      expect(onlyCard().card, reckless);
      verifyNever(() => cards.cardFor(any()));
    });

    test(
      'says why when it cannot be made, and can be asked for again',
      () async {
        when(() => cards.cardFor(any())).thenAnswer(
          (_) async => const Left(NetworkFailure(message: 'nothing listening')),
        );
        cubit.postCard(cue(3), 'reckless', sourceId: 5);
        await pumpEventQueue();

        expect(onlyCard().error, 'nothing listening');
        expect(onlyCard().card, isNull);

        when(() => cards.cardFor(any()))
            .thenAnswer((_) async => const Right(reckless));
        await cubit.loadCard(0);

        expect(onlyCard().card, reckless);
        expect(onlyCard().error, isNull);
      },
    );

    test(
      'asking again makes the card anew, telling the model what was not clear',
      () async {
        const clearer = WordCard(
          term: 'Reckless',
          lemma: 'reckless',
          type: 'word',
          translation: 'لا يبالي بالخطر',
        );
        when(() => cards.cardFor(any(), rejected: 'متهور'))
            .thenAnswer((_) async => const Right(clearer));
        cubit.postCard(cue(3), 'Reckless', sourceId: 5);
        await pumpEventQueue();

        cubit.askAgain(0);
        expect(onlyCard().card, isNull);
        await pumpEventQueue();

        expect(onlyCard().card, clearer);
        verify(() => cards.cardFor(key, rejected: 'متهور')).called(1);
      },
    );

    test(
      'with no source loaded there is nothing to make a card from',
      () async {
        cubit.postCard(cue(3), 'reckless', sourceId: null);
        await pumpEventQueue();

        expect(onlyCard().key, isNull);
        expect(onlyCard().card, isNull);
        verifyNever(() => cards.cardFor(any()));
      },
    );
  });

  group('reaching a line', () {
    test('posts the whole card the first time a word is heard in it', () {
      cubit.reachLine(cue(3), [reckless, pulled], sourceId: 5);

      expect(entries(), hasLength(2));
      expect((entries().first as CardEntry).card, reckless);
      expect((entries().last as CardEntry).card, pulled);
      expect(entries().first, isA<CardEntry>());
    });

    test('posts a chip for every later line the word is heard in', () {
      cubit.reachLine(cue(3), [reckless], sourceId: 5);
      cubit.reachLine(cue(9), [reckless], sourceId: 5);

      expect((entries().last as SeenEntry).term, 'reckless');
      expect((entries().last as SeenEntry).cue, cue(9));
    });

    test('posts nothing at all the second time the same line is reached', () {
      cubit.reachLine(cue(3), [reckless], sourceId: 5);
      cubit.reachLine(cue(3), [reckless], sourceId: 5);

      expect(entries(), hasLength(1));
    });

    test('ignores the words that are not heard in this line', () {
      cubit.reachLine(cue(4), [reckless, pulled], sourceId: 5);

      expect(entries(), isEmpty);
    });

    test('a word whose card is already in the feed becomes a chip', () {
      cubit.reachLine(cue(3), [reckless], sourceId: 5);
      cubit.reachLine(cue(9), [reckless, pulled], sourceId: 5);

      expect(entries().whereType<SeenEntry>(), hasLength(1));
      expect(entries().whereType<CardEntry>(), hasLength(1));
    });
  });

  group('saving a card', () {
    setUp(() => cubit.postCard(cue(3), 'reckless', sourceId: 5));

    test('marks every copy of that card in the feed', () {
      cubit.markSaved(key, saved: true);

      expect(entries().whereType<CardEntry>().every((e) => e.saved), isTrue);
    });

    test('marks them back when the save failed', () {
      cubit.markSaved(key, saved: true);
      cubit.markSaved(key, saved: false);

      expect(entries().whereType<CardEntry>().every((e) => !e.saved), isTrue);
    });

    test('is kept as the card for that line and term', () async {
      when(() => cards.cached(any())).thenReturn(reckless);
      await pumpEventQueue();
      cubit.rememberSaved(onlyCard());

      verify(() => cards.remember(key, reckless.copyWith(saved: true)))
          .called(1);
    });

    test('a card already in the vocabulary says so when it is posted', () {
      when(() => cards.cached(any()))
          .thenReturn(reckless.copyWith(saved: true));

      cubit.postCard(cue(9), 'reckless', sourceId: 5);

      expect((entries().last as CardEntry).saved, isTrue);
    });
  });

  group('picking words in the subtitles', () {
    test('a word is picked and unpicked by the same click', () {
      final ref = WordRef(3, 0, 2);
      cubit.pickWord(ref, cue(3), 'reckless');
      cubit.pickWord(ref, cue(3), 'reckless');

      expect(cubit.state.selected, isEmpty);
    });

    test('the picked words come back in reading order', () {
      cubit.pickWord(const WordRef(9, 0, 1), cue(9), 'b');
      cubit.pickWord(const WordRef(3, 1, 0), cue(3), 'c');
      cubit.pickWord(const WordRef(3, 0, 2), cue(3), 'a');

      expect(cubit.state.pickedWords.map((w) => w.word), ['a', 'c', 'b']);
    });

    test('clearing the selection leaves none picked', () {
      cubit.pickWord(const WordRef(3, 0, 2), cue(3), 'reckless');
      cubit.clearSelection();

      expect(cubit.state.selected, isEmpty);
    });
  });

  group('the ask box', () {
    test(
      'comes forward with what the question is about, and is asked to focus',
      () {
        cubit.togglePanel();
        cubit.askAbout(recklessIn);

        expect(cubit.state.panelOpen, isTrue);
        expect(cubit.state.about, recklessIn);
        expect(cubit.state.focusRequest, 1);
      },
    );

    test('focused with nothing about it, it keeps what it had', () {
      cubit.askAbout(recklessIn);
      cubit.focusAskBox();

      expect(cubit.state.about, recklessIn);
      expect(cubit.state.focusRequest, 2);
    });

    test('the chip can be taken away', () {
      cubit.askAbout(recklessIn);
      cubit.clearAbout();

      expect(cubit.state.about, isNull);
    });
  });

  group('asking a question', () {
    test('puts the question and an empty answer into the feed', () {
      cubit.askQuestion('what happened?');

      expect(
        (entries().first as ChatEntry).message,
        const ChatMessage.user('what happened?'),
      );
      expect((entries().last as ChatEntry).message.role, ChatRole.assistant);
      expect((entries().last as ChatEntry).streaming, isTrue);
    });

    test('carries what the question was about, and takes the chip away', () {
      cubit.askAbout(recklessIn);
      cubit.askQuestion('what does it mean?');

      expect((entries().first as ChatEntry).askingAbout, recklessIn);
      expect((entries().first as ChatEntry).message.text, 'what does it mean?');
      expect(cubit.state.about, isNull);
    });

    test('a question about nothing carries nothing', () {
      cubit.askQuestion('what happened?');

      expect((entries().first as ChatEntry).askingAbout, isNull);
    });

    test('the answer is written into the entry waiting for it', () {
      cubit.askQuestion('what happened?');
      cubit.updateAnswer(text: 'She left.');

      expect((entries().last as ChatEntry).message.text, 'She left.');
      expect((entries().last as ChatEntry).streaming, isTrue);
    });

    test('the question is never written into', () {
      cubit.askQuestion('what happened?');
      cubit.updateAnswer(text: 'She left.');

      expect((entries().first as ChatEntry).message.text, 'what happened?');
    });

    test('an answer that stopped is whole, and no longer streaming', () {
      cubit.askQuestion('what happened?');
      cubit.updateAnswer(text: 'She left.');
      cubit.updateAnswer(text: 'She left. Then.', streaming: false);

      expect((entries().last as ChatEntry).streaming, isFalse);
      expect((entries().last as ChatEntry).message.text, 'She left. Then.');
    });

    test('an answer that never began says why and streams nothing', () {
      cubit.askQuestion('what happened?');
      cubit.failAnswer('The file is still being read; try again in a moment.');

      expect((entries().last as ChatEntry).streaming, isFalse);
      expect(
        (entries().last as ChatEntry).error,
        'The file is still being read; try again in a moment.',
      );
    });

    test('with no answer waiting there is nothing to write into', () {
      cubit.updateAnswer(text: 'nowhere to go');

      expect(entries(), isEmpty);
    });
  });

  group('opening another file', () {
    test(
      'empties the feed and forgets the cards made for the last one',
      () async {
        cubit.postCard(cue(3), 'reckless', sourceId: 5);
        cubit.askAbout(recklessIn);
        await pumpEventQueue();

        cubit.clear();

        expect(entries(), isEmpty);
        expect(cubit.state.about, isNull);
        expect(cubit.state.selected, isEmpty);
        verify(() => cards.forgetAll()).called(1);
      },
    );

    test('the words heard in it are posted again in the new one', () async {
      cubit.reachLine(cue(3), [reckless], sourceId: 5);
      cubit.clear();

      cubit.reachLine(cue(3), [reckless], sourceId: 5);

      expect(entries().single, isA<CardEntry>());
    });

    test('a card that was being made for the old file is not written into the new one', () async {
      final late = Completer<Result<WordCard>>();
      when(() => cards.cardFor(any())).thenAnswer((_) => late.future);
      cubit.postCard(cue(3), 'reckless', sourceId: 5);

      cubit.clear();
      cubit.reachLine(cue(3), [pulled], sourceId: 5);
      late.complete(const Right(reckless));
      await pumpEventQueue();

      expect(entries().single, isA<CardEntry>());
      expect((entries().single as CardEntry).card, pulled);
    });

    test(
      'another learner forgets the cards without emptying the feed',
      () async {
        cubit.postCard(cue(3), 'reckless', sourceId: 5);

        cubit.forgetCards();

        verify(() => cards.forgetAll()).called(1);
        expect(entries(), hasLength(1));
      },
    );
  });
}
