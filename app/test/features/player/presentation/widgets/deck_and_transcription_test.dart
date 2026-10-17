import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/player/presentation/widgets/deck_and_transcription.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/entities/transcription.dart';
import 'package:learnflex/features/subtitles/domain/repositories/transcription_repository.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/transcription_cubit.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/transcription_state.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';
import 'package:learnflex/features/word_cards/domain/repositories/deck_repository.dart';
import 'package:learnflex/features/word_cards/presentation/cubit/deck_cubit.dart';
import 'package:mocktail/mocktail.dart';

class FakeDeck extends Mock implements DeckRepository {}

class FakeTranscriptions extends Mock implements TranscriptionRepository {}

final made = SubtitleSource(kind: SubtitleSourceKind.whisper, locator: 'w1');

const running = TranscriptionProgress(
  step: TranscriptionStep.recognize,
  progress: 0.5,
);

/// Reads the two holders out of the tree, or says it could not.
({DeckCubit? deck, TranscriptionCubit? transcription}) holders(
  WidgetTester tester,
) {
  final context = tester.element(find.byType(Scaffold));
  return (
    deck: context.read<DeckCubit?>(),
    transcription: context.read<TranscriptionCubit?>(),
  );
}

void main() {
  late FakeDeck decks;
  late FakeTranscriptions transcriptions;
  late StreamController<Result<TranscriptionEvent>> events;
  late DeckCubit deck;
  late TranscriptionCubit transcription;
  final transcribed = <SubtitleSource>[];
  final progress = <TranscriptionState>[];
  var deckChanges = 0;

  setUp(() {
    decks = FakeDeck();
    transcriptions = FakeTranscriptions();
    events = StreamController<Result<TranscriptionEvent>>.broadcast();
    transcribed.clear();
    progress.clear();
    deckChanges = 0;
    registerFallbackValue(WordStatus.unknown);
    when(() => decks.answer(any(), any()))
        .thenAnswer((_) async => const Right(unit));
    when(
      () => transcriptions.start(any()),
    ).thenAnswer((_) async => const Right(TranscriptionStarted(done: false)));
    when(() => transcriptions.events(any())).thenAnswer((_) => events.stream);
    deck = DeckCubit(decks, sourceId: 1);
    transcription = TranscriptionCubit(transcriptions, mediaId: 'm1');
  });

  tearDown(() async {
    await deck.close();
    await transcription.close();
    unawaited(events.close());
  });

  Future<void> pump(
    WidgetTester tester, {
    DeckCubit? deck,
    TranscriptionCubit? transcription,
  }) => tester.pumpWidget(
    MaterialApp(
      home: DeckAndTranscription(
        deck: deck,
        transcription: transcription,
        onTranscribed: transcribed.add,
        onProgress: progress.add,
        onDeckChanged: () => deckChanges++,
        child: const Scaffold(body: Text('player')),
      ),
    ),
  );

  group('before a file is open', () {
    // MultiBlocProvider asserts its providers are not empty, and this is the
    // state the player screen is drawn in first.
    testWidgets('the tree below is drawn with neither of them', (tester) async {
      await pump(tester);

      expect(find.text('player'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('neither is in the tree to be read', (tester) async {
      await pump(tester);

      final found = holders(tester);
      expect(found.deck, isNull);
      expect(found.transcription, isNull);
    });
  });

  group('with only a deck', () {
    testWidgets('the deck is in the tree', (tester) async {
      await pump(tester, deck: deck);

      expect(holders(tester).deck, same(deck));
      expect(tester.takeException(), isNull);
    });

    testWidgets('and the recognition is not looked for', (tester) async {
      await pump(tester, deck: deck);

      expect(holders(tester).transcription, isNull);
      expect(tester.takeException(), isNull);
    });
  });

  group('with both', () {
    testWidgets('both are in the tree', (tester) async {
      await pump(tester, deck: deck, transcription: transcription);

      final found = holders(tester);
      expect(found.deck, same(deck));
      expect(found.transcription, same(transcription));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a finished track is reported once', (tester) async {
      await pump(tester, deck: deck, transcription: transcription);
      await transcription.start();

      events.add(const Right(running));
      await tester.pump();
      events.add(Right(TranscriptionSucceeded(made)));
      await tester.pump();

      expect(transcribed, [made]);
      expect(progress.last.progress, 0.5);

      // The recognition is done, so it is not listened to any more.
      events.add(const Right(running));
      await tester.pump();

      expect(transcribed, [made]);
    });

    testWidgets('progress is reported as it comes', (tester) async {
      await pump(tester, deck: deck, transcription: transcription);
      await transcription.start();

      events.add(const Right(running));
      await tester.pump();

      // The start itself says 0; the step is what moved.
      expect(progress.last.progress, 0.5);
      expect(progress.map((s) => s.running), everyElement(isTrue));
    });

    testWidgets('a deck change is reported', (tester) async {
      await pump(tester, deck: deck, transcription: transcription);
      final before = deckChanges;

      await deck.answer('reckless', WordStatus.known);
      await tester.pump();

      expect(deckChanges, greaterThan(before));
    });

    testWidgets('a track asked for again is loaded again', (tester) async {
      await pump(tester, deck: deck, transcription: transcription);

      await transcription.start();
      events.add(Right(TranscriptionSucceeded(made)));
      await tester.pump();
      expect(transcribed, [made]);

      // The sidecar already has this film's track, so a second ask finishes
      // with the same source: it still has to be loaded.
      await transcription.start();
      events.add(Right(TranscriptionSucceeded(made)));
      await tester.pump();
      expect(transcribed, [made, made]);

      // A stop after a track is not a new track.
      await transcription.cancel();
      await tester.pump();
      expect(transcribed, [made, made]);
    });
  });
}
