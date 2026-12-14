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
import 'package:learnflex/features/player/domain/repositories/video_file_picker.dart';
import 'package:learnflex/features/player/presentation/cubit/controls_cubit.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_cubit.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_state.dart';
import 'package:learnflex/features/player/presentation/player_screen.dart';
import 'package:learnflex/features/profiles/domain/entities/profile.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_state.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/word_ref.dart';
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

/// The header follows the controls: it is gone exactly while they are
/// auto-hidden, and back whenever they return.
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

  Future<void> pumpPlayer(
    WidgetTester tester, {
    Size size = const Size(800, 600),
  }) async {
    player = FakeVideoPlayer();
    controls = ControlsCubit(player, hideAfter: hideAfter);
    made = true;
    tester.view.physicalSize = size;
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

  /// The header's title line: no file is open in this harness, so the
  /// localized empty title is what the header shows.
  Finder headerTitle() => find.text('No file open');

  // The round buttons are icon-only: their tooltip is their accessible
  // name, carried on the button's semantics node as its tooltip.
  Finder backButton() => find.byTooltip('Back to library');

  Finder vocabularyButton() => find.byTooltip('Vocabulary');

  testWidgets('playing past the hide wait takes the header with the controls', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpPlayer(tester);

    expect(headerTitle(), findsOneWidget);
    expect(backButton(), findsOneWidget);
    expect(
      tester.getSemantics(backButton()).getSemanticsData().tooltip,
      'Back to library',
    );
    expect(vocabularyButton(), findsOneWidget);
    // The feed goes at the same moment: one condition for all the chrome.
    expect(find.text('Feed'), findsOneWidget);

    await hideControls(tester);

    expect(headerTitle(), findsNothing);
    expect(backButton(), findsNothing);
    expect(vocabularyButton(), findsNothing);
    expect(find.text('Feed'), findsNothing);

    semantics.dispose();
    await pause(tester);
  });

  testWidgets('moving the mouse brings the header back with the controls', (
    tester,
  ) async {
    await pumpPlayer(tester);
    await hideControls(tester);
    expect(headerTitle(), findsNothing);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(120, 300));
    await mouse.moveTo(const Offset(320, 300));
    await settle(tester);

    expect(controls.state.visible, isTrue);
    expect(headerTitle(), findsOneWidget);

    await pause(tester);
  });

  testWidgets('any key brings the header back with the controls', (
    tester,
  ) async {
    await pumpPlayer(tester);
    await hideControls(tester);
    expect(headerTitle(), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await settle(tester);

    expect(controls.state.visible, isTrue);
    expect(headerTitle(), findsOneWidget);

    await pause(tester);
  });

  testWidgets('pausing brings the header back and keeps it there', (
    tester,
  ) async {
    await pumpPlayer(tester);
    await hideControls(tester);
    expect(headerTitle(), findsNothing);

    player.report(playing: false);
    await tester.pump();
    await tester.pump(pastHide);
    await tester.pump();

    expect(controls.state.visible, isTrue);
    expect(headerTitle(), findsOneWidget);
  });

  testWidgets('the selection bar follows the controls, and pausing keeps it', (
    tester,
  ) async {
    // Wide enough for the bar beside the open panel: at 800 px the bar's
    // own row overflows on the base code too (see the phase report).
    await pumpPlayer(tester, size: const Size(1280, 720));
    feed.pickWord(
      const WordRef(0, 0, 0),
      const Cue(0, Duration.zero, Duration(seconds: 2), 'hello world'),
      'hello',
    );
    await settle(tester);
    expect(find.text('Ask about this'), findsOneWidget);

    // Paused, the hide wait never arms: the bar stays while words are picked.
    await tester.pump(pastHide);
    await tester.pump();
    expect(find.text('Ask about this'), findsOneWidget);

    await hideControls(tester);
    expect(find.text('Ask about this'), findsNothing);

    controls.wake();
    await settle(tester);
    expect(find.text('Ask about this'), findsOneWidget);

    await pause(tester);
  });

  testWidgets('nothing overflows at 800x600, header shown or hidden', (
    tester,
  ) async {
    await pumpPlayer(tester);
    expect(headerTitle(), findsOneWidget);
    expect(tester.takeException(), isNull);

    await hideControls(tester);
    expect(headerTitle(), findsNothing);
    expect(tester.takeException(), isNull);

    controls.wake();
    await settle(tester);
    expect(headerTitle(), findsOneWidget);
    expect(tester.takeException(), isNull);

    await pause(tester);
    expect(tester.takeException(), isNull);
  });
}
