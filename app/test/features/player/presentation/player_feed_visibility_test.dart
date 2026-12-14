import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/chat/domain/repositories/chat_repository.dart';
import 'package:learnflex/features/chat/domain/usecases/ask_question.dart';
import 'package:learnflex/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:learnflex/features/feed/presentation/cubit/feed_cubit.dart';
import 'package:learnflex/features/feed/presentation/widgets/feed_list.dart';
import 'package:learnflex/features/player/domain/repositories/video_file_picker.dart';
import 'package:learnflex/features/player/presentation/cubit/controls_cubit.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_cubit.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_state.dart';
import 'package:learnflex/features/player/presentation/player_screen.dart';
import 'package:learnflex/features/profiles/domain/entities/profile.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_state.dart';
import 'package:learnflex/features/subtitles/domain/repositories/transcription_repository.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_cubit.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_state.dart';
import 'package:learnflex/features/vocabulary/domain/repositories/vocabulary_repository.dart';
import 'package:learnflex/features/word_cards/domain/repositories/deck_repository.dart';
import 'package:learnflex/features/word_cards/domain/repositories/word_card_repository.dart';
import 'package:learnflex/l10n/app_localizations.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/fake_video_player.dart';

class FakePlaybackCubit extends MockCubit<PlaybackState>
    implements PlaybackCubit {}

class FakeSubtitlesCubit extends MockCubit<SubtitlesState>
    implements SubtitlesCubit {}

class FakeProfilesCubit extends MockCubit<ProfilesState>
    implements ProfilesCubit {}

class FakeSurface extends Mock implements VideoController {}

class FakeCards extends Mock implements WordCardRepository {}

class FakeChat extends Mock implements ChatRepository {}

class FakeVocabulary extends Mock implements VocabularyRepository {}

class FakePicker extends Mock implements VideoFilePicker {}

class FakeDecks extends Mock implements DeckRepository {}

class FakeTranscriptions extends Mock implements TranscriptionRepository {}

/// The feed follows the controls: it is gone exactly while they are
/// auto-hidden, and whatever it held is still there when they return.
void main() {
  const hideAfter = Duration(milliseconds: 100);
  const pastHide = Duration(milliseconds: 160);

  // Made in [pumpPlayer], inside the test body: a timer armed from a cubit
  // made in setUp belongs to the real zone, and a pumped wait never fires it.
  late FakeVideoPlayer player;
  late ControlsCubit controls;
  var made = false;
  late FeedCubit feed;
  late ChatCubit chat;

  late FakePlaybackCubit playback;
  late FakeSubtitlesCubit subtitles;
  late FakeProfilesCubit profiles;

  setUp(() {
    registerFallbackValue((path: 'film.mp4', resume: null, prewatch: false));
    registerFallbackValue(Duration.zero);
    made = false;
    feed = FeedCubit(FakeCards());
    chat = ChatCubit(AskQuestion(FakeChat()));

    playback = FakePlaybackCubit();
    when(() => playback.state).thenReturn(const PlaybackState());
    when(() => playback.open(any())).thenAnswer((_) async {});
    when(() => playback.pause()).thenAnswer((_) async {});
    when(() => playback.playOrPause()).thenAnswer((_) async {});
    when(() => playback.seekBy(any())).thenAnswer((_) async {});

    subtitles = FakeSubtitlesCubit();
    when(() => subtitles.state).thenReturn(const SubtitlesState());

    profiles = FakeProfilesCubit();
    when(() => profiles.state).thenReturn(
      const ProfilesState(
        all: [
          Profile(
            id: 1,
            name: 'A',
            nativeLang: 'ar',
            targetLang: 'en',
            level: 'B1',
          ),
        ],
        activeId: 1,
      ),
    );
  });

  tearDown(() async {
    if (made) {
      await controls.close();
      await player.close();
    }
    await feed.close();
    await chat.close();
  });

  Future<void> pumpPlayer(WidgetTester tester) async {
    player = FakeVideoPlayer();
    controls = ControlsCubit(player, hideAfter: hideAfter);
    made = true;
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MultiBlocProvider(
          providers: [
            BlocProvider<PlaybackCubit>.value(value: playback),
            BlocProvider<SubtitlesCubit>.value(value: subtitles),
            BlocProvider<ProfilesCubit>.value(value: profiles),
            BlocProvider<FeedCubit>.value(value: feed),
            BlocProvider<ChatCubit>.value(value: chat),
            BlocProvider<ControlsCubit>.value(value: controls),
          ],
          child: PlayerScreen(
            request: (path: 'film.mp4', resume: null, prewatch: false),
            player: player,
            surface: FakeSurface(),
            picker: FakePicker(),
            vocabulary: FakeVocabulary(),
            decks: FakeDecks(),
            transcriptions: FakeTranscriptions(),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  /// Playing, and nobody moves anything for the hide wait.
  Future<void> hideControls(WidgetTester tester) async {
    player.report(playing: true);
    await tester.pump();
    await tester.pump(pastHide);
    await tester.pump();
    expect(controls.state.visible, isFalse);
  }

  /// Two frames: a cubit's news reaches its builders a frame after the pump
  /// that follows the call which made it.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  /// Pausing cancels the hide wait, so no timer outlives the test.
  Future<void> pause(WidgetTester tester) async {
    player.report(playing: false);
    await settle(tester);
  }

  /// The panel's title: drawn whether the panel is open or shut to its bar,
  /// and gone only when the panel itself is gone.
  Finder feedTitle() => find.text('Feed');

  /// A conversation entry, by the words it shows: entries are drawn as
  /// selectable text, which a plain text search does not reach.
  Finder entryText(String text) => find.byWidgetPredicate(
    (widget) => widget is SelectableText && widget.data == text,
  );

  String draft(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField)).controller!.text;

  testWidgets('playing past the hide wait takes the feed with the controls', (
    tester,
  ) async {
    await pumpPlayer(tester);
    feed.askQuestion('a question about the scene');
    await settle(tester);

    expect(feedTitle(), findsOneWidget);
    expect(entryText('a question about the scene'), findsOneWidget);

    await hideControls(tester);

    expect(feedTitle(), findsNothing);
    expect(entryText('a question about the scene'), findsNothing);
  });

  testWidgets('moving the mouse brings the feed back with the controls', (
    tester,
  ) async {
    await pumpPlayer(tester);
    await hideControls(tester);
    expect(feedTitle(), findsNothing);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(120, 300));
    await mouse.moveTo(const Offset(320, 300));
    await settle(tester);

    expect(controls.state.visible, isTrue);
    expect(feedTitle(), findsOneWidget);

    await pause(tester);
  });

  testWidgets('any key brings the feed back with the controls', (tester) async {
    await pumpPlayer(tester);
    await hideControls(tester);
    expect(feedTitle(), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await settle(tester);

    expect(controls.state.visible, isTrue);
    expect(feedTitle(), findsOneWidget);

    await pause(tester);
  });

  testWidgets('pausing brings the feed back and keeps it there', (
    tester,
  ) async {
    await pumpPlayer(tester);
    await hideControls(tester);
    expect(feedTitle(), findsNothing);

    player.report(playing: false);
    await tester.pump();
    await tester.pump(pastHide);
    await tester.pump();

    expect(controls.state.visible, isTrue);
    expect(feedTitle(), findsOneWidget);
  });

  testWidgets('the ask draft survives the feed hiding and returning', (
    tester,
  ) async {
    await pumpPlayer(tester);
    feed.askQuestion('a question about the scene');
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'a half-written question');
    await tester.pump();
    expect(draft(tester), 'a half-written question');

    await hideControls(tester);
    expect(feedTitle(), findsNothing);

    controls.wake();
    await settle(tester);

    expect(feedTitle(), findsOneWidget);
    expect(entryText('a question about the scene'), findsOneWidget);
    expect(draft(tester), 'a half-written question');

    await pause(tester);
  });

  testWidgets('the feed list keeps its scroll place across a hide and show', (
    tester,
  ) async {
    await pumpPlayer(tester);
    for (var i = 0; i < 14; i++) {
      feed.askQuestion('question number $i');
    }
    await settle(tester);

    // The list's own scrollable: the reversed one, not the selectable text's
    // own inside each entry.
    final list = find.descendant(
      of: find.byType(FeedList),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.up,
      ),
    );
    await tester.drag(list, const Offset(0, 280));
    await tester.pumpAndSettle();
    final before = tester.state<ScrollableState>(list).position.pixels;
    expect(before, greaterThan(0));

    await hideControls(tester);
    controls.wake();
    await settle(tester);

    final after = tester.state<ScrollableState>(list).position.pixels;
    expect(after, closeTo(before, 1));

    await pause(tester);
  });

  testWidgets('the shut panel keeps its draft, and hides with the controls', (
    tester,
  ) async {
    await pumpPlayer(tester);
    await tester.enterText(find.byType(TextField), 'a half-written question');
    await tester.pump();

    feed.togglePanel();
    await settle(tester);
    // Shut to its bar: the bar stays, the ask box is gone.
    expect(feedTitle(), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    await hideControls(tester);
    expect(feedTitle(), findsNothing);

    controls.wake();
    await settle(tester);
    expect(feedTitle(), findsOneWidget);

    feed.togglePanel();
    await settle(tester);
    expect(draft(tester), 'a half-written question');

    await pause(tester);
  });

  testWidgets('nothing overflows at 800x600, feed shown or hidden', (
    tester,
  ) async {
    await pumpPlayer(tester);
    expect(tester.takeException(), isNull);

    await hideControls(tester);
    expect(tester.takeException(), isNull);

    controls.wake();
    await settle(tester);
    expect(tester.takeException(), isNull);

    await pause(tester);
    expect(tester.takeException(), isNull);
  });

  // The screen reads its copy through the app's delegates; kept named here so
  // the harness above stays honest about the locale it pumps.
  testWidgets('the feed title is the localized one', (tester) async {
    await pumpPlayer(tester);

    final l10n = AppLocalizations.of(tester.element(feedTitle()));
    expect(feedTitle(), findsOneWidget);
    expect(l10n.panelFeed, 'Feed');
  });
}
