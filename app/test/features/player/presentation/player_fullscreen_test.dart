import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/routing/routes.dart';
import 'package:learnflex/core/widgets/title_bar.dart';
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
import 'package:learnflex/features/subtitles/domain/repositories/transcription_repository.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_cubit.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_state.dart';
import 'package:learnflex/features/vocabulary/domain/repositories/vocabulary_repository.dart';
import 'package:learnflex/features/word_cards/domain/repositories/deck_repository.dart';
import 'package:learnflex/features/word_cards/domain/repositories/word_card_repository.dart';
import 'package:learnflex/l10n/app_localizations.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/fake_video_player.dart';
import 'fake_window.dart';

class FakePlaybackCubit extends MockCubit<PlaybackState>
    implements PlaybackCubit {}

class FakeSubtitlesCubit extends MockCubit<SubtitlesState>
    implements SubtitlesCubit {}

class FakeProfilesCubit extends MockCubit<ProfilesState>
    implements ProfilesCubit {}

class FakeSurface extends Mock implements VideoController {}

class FakePlayer extends Mock implements Player {}

class FakePlayerStream extends Mock implements PlayerStream {}

class FakePlayerState extends Mock implements PlayerState {}

class FakeCards extends Mock implements WordCardRepository {}

class FakeChat extends Mock implements ChatRepository {}

class FakeVocabulary extends Mock implements VocabularyRepository {}

class FakePicker extends Mock implements VideoFilePicker {}

class FakeDecks extends Mock implements DeckRepository {}

class FakeTranscriptions extends Mock implements TranscriptionRepository {}

/// The window's fullscreen, as the picture and the pointer answer it:
/// double-click toggles it, the window's own fullscreen is taken as it comes,
/// and the chrome that goes while nobody is active takes the app's title bar
/// and the pointer with it.
void main() {
  const hideAfter = Duration(milliseconds: 100);
  const pastHide = Duration(milliseconds: 160);

  /// Where the picture is, clear of the header above and the bar below.
  const onThePicture = Offset(250, 300);

  /// The gap between the two clicks of a double-click: long enough for two
  /// separate taps, short enough to be one double-click.
  const betweenClicks = Duration(milliseconds: 100);

  /// How long the double-click recogniser holds its own countdown after the
  /// second click, which the test waits out so nothing outlives it.
  const recogniserCountdown = Duration(milliseconds: 60);

  /// The device a test mouse gesture reports itself as.
  const mouseDevice = 1;

  late FakeVideoPlayer player;
  late FakeWindow window;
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

  /// A surface that never draws a frame: the picture stays black and quiet,
  /// which is all a fullscreen gesture needs of it.
  VideoController silentSurface() {
    final surface = FakeSurface();
    final enginePlayer = FakePlayer();
    final stream = FakePlayerStream();
    final state = FakePlayerState();
    when(() => state.playing).thenReturn(false);
    when(() => stream.width).thenAnswer((_) => const Stream<int?>.empty());
    when(() => stream.height).thenAnswer((_) => const Stream<int?>.empty());
    when(() => stream.playing).thenAnswer((_) => const Stream<bool>.empty());
    when(() => enginePlayer.stream).thenReturn(stream);
    when(() => enginePlayer.state).thenReturn(state);
    when(() => surface.player).thenReturn(enginePlayer);
    when(() => surface.notifier).thenReturn(
      ValueNotifier<PlatformVideoController?>(null),
    );
    return surface;
  }

  /// [open] is the file on screen: without one there is no picture to give
  /// the window to. [prewatch] is that file still at the pre-watch screen.
  Future<void> pumpPlayer(
    WidgetTester tester, {
    bool open = true,
    bool prewatch = false,
    Size size = const Size(800, 600),
  }) async {
    window = FakeWindow();
    if (open) {
      when(() => playback.state)
          .thenReturn(PlaybackState(path: 'film.mp4', prewatch: prewatch));
    }
    player = WindowedPlayer(window);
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
        routes: {Routes.vocabulary: (_) => const SizedBox.shrink()},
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
            surface: silentSurface(),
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

  /// Two clicks in the same place, as a double-click arrives.
  Future<void> doubleClick(WidgetTester tester) async {
    await tester.tapAt(onThePicture);
    await tester.pump(betweenClicks);
    await tester.tapAt(onThePicture);
    await tester.pump();
    await tester.pump(recogniserCountdown);
  }

  /// Playing, and nobody moves anything for the hide wait.
  Future<void> hideChrome(WidgetTester tester) async {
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

  /// The window's own fullscreen event, as the window manager reports it.
  /// The window's own state is what the event is about, so the test sets
  /// that too: [FakeWindow.fullscreen].
  Future<void> windowSays(WidgetTester tester, String eventName) async {
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          'window_manager',
          const StandardMethodCodec().encodeMethodCall(
            MethodCall('onEvent', <String, Object?>{'eventName': eventName}),
          ),
          (_) {},
        );
    await settle(tester);
  }

  testWidgets('double-clicking the picture enters fullscreen and again leaves '
      'it', (tester) async {
    await pumpPlayer(tester);
    expect(controls.state.fullscreen, isFalse);

    await doubleClick(tester);
    expect(controls.state.fullscreen, isTrue);
    expect(player.fullscreen, [true]);

    await doubleClick(tester);
    expect(controls.state.fullscreen, isFalse);
    expect(player.fullscreen, [true, false]);
  });

  testWidgets('double-clicking with no picture open leaves the window alone', (
    tester,
  ) async {
    await pumpPlayer(tester, open: false);

    await doubleClick(tester);

    expect(controls.state.fullscreen, isFalse);
    expect(player.fullscreen, isEmpty);
  });

  testWidgets('a window that is already fullscreen comes out on the next '
      'double-click, whatever the controls last heard', (tester) async {
    await pumpPlayer(tester);
    // The window went fullscreen and the controls were never told: the toggle
    // must ask the window which way it goes, not the state it believes.
    window.fullscreen = true;

    await doubleClick(tester);

    expect(window.fullscreen, isFalse);
    expect(controls.state.fullscreen, isFalse);
    expect(controls.state.fullscreen, window.fullscreen);
  });

  testWidgets('the window fullscreen entered from outside reaches the '
      'controls, without asking the engine', (tester) async {
    await pumpPlayer(tester);

    window.fullscreen = true;
    await windowSays(tester, 'enter-full-screen');
    expect(controls.state.fullscreen, isTrue);
    expect(player.fullscreen, isEmpty);

    window.fullscreen = false;
    await windowSays(tester, 'leave-full-screen');
    expect(controls.state.fullscreen, isFalse);
    expect(player.fullscreen, isEmpty);
  });

  testWidgets('a window event the window no longer agrees with leaves the '
      'controls where the window really is', (tester) async {
    await pumpPlayer(tester);
    // A fullscreen the window has already given up while its event was on its
    // way: the controls take the window at its word, not the event's.
    window.fullscreen = false;

    await windowSays(tester, 'enter-full-screen');

    expect(controls.state.fullscreen, isFalse);
  });

  testWidgets('leaving the player leaves the windowed window behind', (
    tester,
  ) async {
    await pumpPlayer(tester);
    await doubleClick(tester);
    expect(window.fullscreen, isTrue);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    expect(window.fullscreen, isFalse);
    expect(player.fullscreen, [true, false]);
  });

  testWidgets('Escape leaves fullscreen from the pre-watch screen', (
    tester,
  ) async {
    await pumpPlayer(tester, prewatch: true, size: const Size(1280, 800));
    await controls.toggleFullscreen();
    expect(window.fullscreen, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);

    expect(window.fullscreen, isFalse);
    expect(controls.state.fullscreen, window.fullscreen);
  });

  testWidgets('the control bar button turns the window over both ways', (
    tester,
  ) async {
    await pumpPlayer(tester);
    final l10n = AppLocalizations.of(tester.element(find.byType(PlayerScreen)));

    await tester.tap(find.byTooltip(l10n.fullscreen));
    await settle(tester);
    expect(window.fullscreen, isTrue);
    expect(controls.state.fullscreen, window.fullscreen);

    await tester.tap(find.byTooltip(l10n.exitFullscreen));
    await settle(tester);
    expect(window.fullscreen, isFalse);
    expect(controls.state.fullscreen, window.fullscreen);
  });

  testWidgets('a screen put over the player does not inherit its fullscreen', (
    tester,
  ) async {
    await pumpPlayer(tester);
    await doubleClick(tester);
    expect(window.fullscreen, isTrue);
    final l10n = AppLocalizations.of(tester.element(find.byType(PlayerScreen)));

    await tester.tap(find.byTooltip(l10n.vocabulary));
    await settle(tester);

    expect(window.fullscreen, isFalse);
  });

  testWidgets('Escape leaves fullscreen the controls never heard of', (
    tester,
  ) async {
    await pumpPlayer(tester);
    window.fullscreen = true;

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);

    expect(window.fullscreen, isFalse);
    expect(controls.state.fullscreen, isFalse);
  });

  testWidgets('fullscreen entered from outside leaves the pointer a way back '
      'to the chrome', (tester) async {
    await pumpPlayer(tester);
    await hideChrome(tester);

    await windowSays(tester, 'enter-full-screen');

    expect(controls.state.visible, isTrue);

    await pause(tester);
  });

  testWidgets('the pointer is hidden while the chrome is idle, and back with '
      'it', (tester) async {
    await pumpPlayer(tester);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: onThePicture);
    await mouse.moveTo(onThePicture + const Offset(4, 4));
    await settle(tester);

    expect(
      tester.binding.mouseTracker.debugDeviceActiveCursor(mouseDevice),
      isNot(SystemMouseCursors.none),
    );

    await hideChrome(tester);

    expect(
      tester.binding.mouseTracker.debugDeviceActiveCursor(mouseDevice),
      SystemMouseCursors.none,
    );

    controls.wake();
    await settle(tester);

    expect(
      tester.binding.mouseTracker.debugDeviceActiveCursor(mouseDevice),
      isNot(SystemMouseCursors.none),
    );

    await mouse.removePointer();
    await pause(tester);
  });

  testWidgets('the app title bar leaves with the chrome and comes back with '
      'it', (tester) async {
    await pumpPlayer(tester);
    expect(titleBarShown.value, isTrue);

    await hideChrome(tester);
    expect(titleBarShown.value, isFalse);

    controls.wake();
    await settle(tester);
    expect(titleBarShown.value, isTrue);

    await pause(tester);
  });

  testWidgets('leaving the player gives the app title bar back', (
    tester,
  ) async {
    await pumpPlayer(tester);
    await hideChrome(tester);
    expect(titleBarShown.value, isFalse);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pump();

    expect(titleBarShown.value, isTrue);
  });
}
