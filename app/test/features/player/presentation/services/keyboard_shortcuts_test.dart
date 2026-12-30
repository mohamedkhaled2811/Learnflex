import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/feed/presentation/cubit/feed_cubit.dart';
import 'package:learnflex/features/player/domain/entities/media_session.dart';
import 'package:learnflex/features/player/domain/entities/player_preferences.dart';
import 'package:learnflex/features/player/domain/repositories/media_repository.dart';
import 'package:learnflex/features/player/domain/repositories/player_preferences_repository.dart';
import 'package:learnflex/features/player/domain/usecases/replay_line.dart';
import 'package:learnflex/features/player/domain/usecases/save_position.dart';
import 'package:learnflex/features/player/domain/usecases/seek_by.dart';
import 'package:learnflex/features/player/presentation/cubit/controls_cubit.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_cubit.dart';
import 'package:learnflex/features/player/presentation/services/keyboard_shortcuts.dart';
import 'package:learnflex/features/player/presentation/services/window_fullscreen.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_load_update.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/repositories/subtitle_repository.dart';
import 'package:learnflex/features/subtitles/domain/usecases/pick_default_source.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_cubit.dart';
import 'package:learnflex/features/word_cards/domain/repositories/word_card_repository.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../support/fake_video_player.dart';
import '../fake_window.dart';

class FakeMedia extends Mock implements MediaRepository {}

class FakePreferences extends Mock implements PlayerPreferencesRepository {}

class FakeSubtitles extends Mock implements SubtitleRepository {}

class FakePicker extends Mock implements SubtitleFilePicker {}

class FakeCards extends Mock implements WordCardRepository {}

const english = SubtitleSource(
  kind: SubtitleSourceKind.external,
  locator: '/films/one.en.srt',
  lang: 'en',
  codec: 'srt',
);

final oneLine = [
  Cue(0, Duration.zero, const Duration(milliseconds: 900), 'line 0'),
  Cue(
    1,
    const Duration(seconds: 1),
    const Duration(milliseconds: 1900),
    'line 1',
  ),
];

void main() {
  late FakeVideoPlayer player;
  late FakeWindow window;
  late FakeMedia media;
  late FakePreferences preferences;
  late FakeSubtitles subtitleRepo;
  late FakePicker picker;
  late FakeCards cards;
  late PlaybackCubit playback;
  late SubtitlesCubit subtitles;
  late FeedCubit feed;
  late ControlsCubit controls;
  late WindowFullscreen windowFullscreen;

  /// What K and D answered, and whether the quiz still has a card to answer.
  late List<bool> answered;
  late bool quizOpen;
  late int translated;

  setUpAll(() {
    registerFallbackValue(Duration.zero);
    registerFallbackValue(false);
    registerFallbackValue('');
    registerFallbackValue(english);
    registerFallbackValue(const (subtitles: 'fallback', allFiles: 'fallback'));
  });

  setUp(() {
    window = FakeWindow();
    player = WindowedPlayer(window);
    media = FakeMedia();
    preferences = FakePreferences();
    subtitleRepo = FakeSubtitles();
    picker = FakePicker();
    cards = FakeCards();
    answered = [];
    quizOpen = true;
    translated = 0;

    when(() => media.open(any()))
        .thenAnswer((_) async => const Right(MediaSession(mediaId: 'm1')));
    when(
      () => media.savePosition(
        any(),
        position: any(named: 'position'),
        finished: any(named: 'finished'),
      ),
    ).thenAnswer((_) async => const Right(unit));
    when(() => preferences.load())
        .thenAnswer((_) async => const Right(PlayerPreferences()));
    when(
      () => preferences.save(
        pauseOnUnknown: any(named: 'pauseOnUnknown'),
        whisperModel: any(named: 'whisperModel'),
      ),
    ).thenAnswer((_) async => const Right(unit));
    when(
      () => subtitleRepo.watchCues(
        mediaId: any(named: 'mediaId'),
        source: any(named: 'source'),
      ),
    ).thenAnswer(
      (_) => Stream.value(
        Right(
          SubtitleLoadUpdate(
            sourceId: 7,
            cues: oneLine,
            isComplete: true,
            progress: 1,
          ),
        ),
      ),
    );
    when(
      () => subtitleRepo.saveOffset(
        mediaId: any(named: 'mediaId'),
        offset: any(named: 'offset'),
      ),
    ).thenAnswer((_) async => const Right(unit));
    when(() => picker.pick(any())).thenAnswer((_) async => null);
    when(() => cards.forgetAll()).thenReturn(null);

    playback = PlaybackCubit(
      player,
      media,
      preferences,
      SavePosition(media),
      SeekBy(player),
      ReplayLine(player),
      // Long enough that the save ticker never fires during a test.
      every: const Duration(hours: 1),
    );
    subtitles = SubtitlesCubit(subtitleRepo, picker, const PickDefaultSource());
    feed = FeedCubit(cards);
    // A bar that hides a second after the last activity while playing, so the
    // timer it arms is run inside the test rather than left pending.
    controls = ControlsCubit(player, hideAfter: const Duration(seconds: 1));
    windowFullscreen = WindowFullscreen(controls);
  });

  tearDown(() async {
    await playback.close();
    await subtitles.close();
    await feed.close();
    await controls.close();
    await player.close();
  });

  /// The service, on a route of its own: `ModalRoute.of` needs a real route, and
  /// a focused field needs a real focus tree.
  Future<KeyboardShortcuts> mounted(WidgetTester tester, {Widget? body}) async {
    late BuildContext route;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            route = context;
            return body ?? const SizedBox.shrink();
          },
        ),
      ),
    );
    return KeyboardShortcuts(
      context: route,
      playback: playback,
      subtitles: subtitles,
      feed: feed,
      controls: controls,
      windowFullscreen: windowFullscreen,
      onQuizAnswer: (known) {
        if (!quizOpen) return false;
        answered.add(known);
        return true;
      },
      onTranslateLine: () => translated++,
    );
  }

  /// The handler reads the logical key alone, so the physical one is whichever
  /// key the event happens to stand for.
  KeyEvent press(LogicalKeyboardKey key) => KeyDownEvent(
    physicalKey: PhysicalKeyboardKey.space,
    logicalKey: key,
    timeStamp: Duration.zero,
  );

  KeyEvent repeat(LogicalKeyboardKey key) => KeyRepeatEvent(
    physicalKey: PhysicalKeyboardKey.space,
    logicalKey: key,
    timeStamp: Duration.zero,
  );

  KeyEvent release(LogicalKeyboardKey key) => KeyUpEvent(
    physicalKey: PhysicalKeyboardKey.space,
    logicalKey: key,
    timeStamp: Duration.zero,
  );

  /// Playing, with the bar hidden once the wait runs out.
  Future<void> hideBar(WidgetTester tester) async {
    controls.setPlaying(true);
    await tester.pump(const Duration(seconds: 1));
    expect(controls.state.visible, isFalse);
  }

  testWidgets('a key on its way up is none of the service business', (
    tester,
  ) async {
    final shortcuts = await mounted(tester);

    expect(
      shortcuts.onKey(
        KeyUpEvent(
          physicalKey: PhysicalKeyboardKey.space,
          logicalKey: LogicalKeyboardKey.space,
          timeStamp: Duration.zero,
        ),
      ),
      isFalse,
    );
    expect(player.plays, 0);
    expect(player.pauses, 0);
  });

  testWidgets('a key nothing answers to is left to the focus tree', (
    tester,
  ) async {
    final shortcuts = await mounted(tester);

    expect(shortcuts.onKey(press(LogicalKeyboardKey.keyZ)), isFalse);
  });

  testWidgets('any key down shows the hidden bar, mapped or not', (
    tester,
  ) async {
    final shortcuts = await mounted(tester);
    await hideBar(tester);

    // Unmapped: not ours to run, but still activity for the bar.
    expect(shortcuts.onKey(press(LogicalKeyboardKey.keyZ)), isFalse);
    expect(controls.state.visible, isTrue);

    // The wait restarted, so the bar hides again after it.
    await tester.pump(const Duration(seconds: 1));
    expect(controls.state.visible, isFalse);

    // Mapped, too.
    expect(shortcuts.onKey(press(LogicalKeyboardKey.arrowRight)), isTrue);
    expect(controls.state.visible, isTrue);
    await tester.pump(const Duration(seconds: 1));
    expect(controls.state.visible, isFalse);
  });

  testWidgets('a held key shows the hidden bar again', (tester) async {
    final shortcuts = await mounted(tester);
    await hideBar(tester);

    // A held R runs nothing, but the hold is still activity.
    expect(shortcuts.onKey(repeat(LogicalKeyboardKey.keyR)), isFalse);
    expect(controls.state.visible, isTrue);

    await tester.pump(const Duration(seconds: 1));
    expect(controls.state.visible, isFalse);
  });

  testWidgets('a key on its way up does not show the hidden bar', (
    tester,
  ) async {
    final shortcuts = await mounted(tester);
    await hideBar(tester);

    expect(shortcuts.onKey(release(LogicalKeyboardKey.space)), isFalse);
    expect(controls.state.visible, isFalse);
  });

  testWidgets('a key shows the bar even while a question is being typed', (
    tester,
  ) async {
    final shortcuts = await mounted(
      tester,
      body: const Material(child: TextField()),
    );
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await hideBar(tester);

    // The shortcut is turned away, but the bar still comes back.
    expect(shortcuts.onKey(press(LogicalKeyboardKey.space)), isFalse);
    expect(player.plays, 0);
    expect(controls.state.visible, isTrue);

    await tester.pump(const Duration(seconds: 1));
    expect(controls.state.visible, isFalse);
  });

  testWidgets('while a question is being typed, only Escape is ours', (
    tester,
  ) async {
    final shortcuts = await mounted(
      tester,
      body: const Material(child: TextField()),
    );
    await tester.tap(find.byType(TextField));
    await tester.pump();

    expect(shortcuts.onKey(press(LogicalKeyboardKey.space)), isFalse);
    expect(player.plays, 0);
    expect(player.pauses, 0);

    expect(shortcuts.onKey(press(LogicalKeyboardKey.escape)), isTrue);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorStateOfType<EditableTextState>(),
      isNull,
    );
  });

  testWidgets('Escape leaves fullscreen from the ask box being typed in', (
    tester,
  ) async {
    final shortcuts = await mounted(
      tester,
      body: const Material(child: TextField()),
    );
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await controls.toggleFullscreen();

    expect(shortcuts.onKey(press(LogicalKeyboardKey.escape)), isTrue);
    await tester.pump();

    expect(player.fullscreen, [true, false]);
  });

  testWidgets('Escape leaves fullscreen at the pre-watch screen', (
    tester,
  ) async {
    final shortcuts = await mounted(tester);
    await playback.open((path: '/films/one.mkv', resume: null, prewatch: true));
    await controls.toggleFullscreen();

    expect(shortcuts.onKey(press(LogicalKeyboardKey.escape)), isTrue);
    await tester.pump();

    expect(player.fullscreen, [true, false]);
  });

  testWidgets('F turns the window over both ways', (tester) async {
    final shortcuts = await mounted(tester);

    expect(shortcuts.onKey(press(LogicalKeyboardKey.keyF)), isTrue);
    await tester.pump();
    expect(window.fullscreen, isTrue);

    expect(shortcuts.onKey(press(LogicalKeyboardKey.keyF)), isTrue);
    await tester.pump();
    expect(window.fullscreen, isFalse);
    expect(player.fullscreen, [true, false]);
  });

  testWidgets('an arrow repeats and R does not', (tester) async {
    final shortcuts = await mounted(tester);

    expect(shortcuts.onKey(repeat(LogicalKeyboardKey.arrowRight)), isTrue);
    expect(player.seeks, [const Duration(seconds: 5)]);

    expect(shortcuts.onKey(repeat(LogicalKeyboardKey.keyR)), isFalse);

    // Five seconds back from five, which is zero and not less.
    expect(shortcuts.onKey(press(LogicalKeyboardKey.arrowLeft)), isTrue);
    expect(player.seeks.last, Duration.zero);
  });

  testWidgets('Space plays and pauses, and F turns the window over', (
    tester,
  ) async {
    final shortcuts = await mounted(tester);

    expect(shortcuts.onKey(press(LogicalKeyboardKey.space)), isTrue);
    expect(player.plays, 1);

    player.report(playing: true);
    expect(shortcuts.onKey(press(LogicalKeyboardKey.space)), isTrue);
    expect(player.pauses, 1);

    expect(shortcuts.onKey(press(LogicalKeyboardKey.keyF)), isTrue);
    await tester.pump();
    expect(player.fullscreen, [true]);
    expect(window.fullscreen, isTrue);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Escape leaves fullscreen, and does nothing when there is none', (
    tester,
  ) async {
    final shortcuts = await mounted(tester);

    expect(shortcuts.onKey(press(LogicalKeyboardKey.escape)), isTrue);
    await tester.pump();
    expect(player.fullscreen, isEmpty);

    await controls.toggleFullscreen();
    expect(shortcuts.onKey(press(LogicalKeyboardKey.escape)), isTrue);
    await tester.pump();
    expect(player.fullscreen, [true, false]);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the panel, the two toggles, the ask box and the card answer', (
    tester,
  ) async {
    final shortcuts = await mounted(tester);

    expect(shortcuts.onKey(press(LogicalKeyboardKey.keyT)), isTrue);
    expect(feed.state.panelOpen, isFalse);

    expect(shortcuts.onKey(press(LogicalKeyboardKey.keyB)), isTrue);
    expect(subtitles.state.blur, isTrue);

    expect(shortcuts.onKey(press(LogicalKeyboardKey.keyL)), isTrue);
    expect(subtitles.state.showNative, isFalse);

    expect(shortcuts.onKey(press(LogicalKeyboardKey.keyC)), isTrue);
    expect(translated, 1);

    // A: pause, open the panel, put the caret in the ask box.
    expect(shortcuts.onKey(press(LogicalKeyboardKey.keyA)), isTrue);
    expect(player.pauses, 1);
    expect(feed.state.panelOpen, isTrue);
    expect(feed.state.focusRequest, 1);
  });

  testWidgets('the brackets move the cues by a hundred milliseconds', (
    tester,
  ) async {
    final shortcuts = await mounted(tester);

    expect(shortcuts.onKey(press(LogicalKeyboardKey.bracketRight)), isTrue);
    expect(subtitles.state.offset, const Duration(milliseconds: 100));

    expect(shortcuts.onKey(press(LogicalKeyboardKey.bracketLeft)), isTrue);
    expect(subtitles.state.offset, Duration.zero);
  });

  testWidgets('R replays the line being heard', (tester) async {
    final shortcuts = await mounted(tester);
    await tester.runAsync(
      () => subtitles.sourcesLoaded(
        const [english],
        offset: Duration.zero,
        targetLang: 'en',
        nativeLang: 'ar',
        mediaId: 'm1',
      ),
    );
    player.at = const Duration(milliseconds: 500);

    expect(shortcuts.onKey(press(LogicalKeyboardKey.keyR)), isTrue);
    expect(player.seeks, [Duration.zero]);
    expect(player.plays, 1);
  });

  testWidgets('the pre-watch keys answer the quiz, and stop when it is over', (
    tester,
  ) async {
    final shortcuts = await mounted(tester);
    await playback.open((path: '/films/one.mkv', resume: null, prewatch: true));

    expect(shortcuts.onKey(press(LogicalKeyboardKey.keyK)), isTrue);
    expect(answered, [true]);

    expect(shortcuts.onKey(press(LogicalKeyboardKey.arrowLeft)), isTrue);
    expect(answered, [true, false]);

    // A quiz with nothing left to answer: the key is not the service's to take.
    quizOpen = false;
    expect(shortcuts.onKey(press(LogicalKeyboardKey.keyD)), isFalse);
  });

  testWidgets('registering hears real keys, and unregistering stops', (
    tester,
  ) async {
    final shortcuts = await mounted(tester);

    shortcuts.register();
    addTearDown(shortcuts.unregister);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);

    expect(player.plays, 1);

    shortcuts.unregister();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);

    expect(player.plays, 1);
  });

  testWidgets('an arrow seeks without moving the focus to a button', (
    tester,
  ) async {
    late KeyboardShortcuts shortcuts;
    shortcuts = await mounted(
      tester,
      body: Builder(
        builder: (_) => FocusScope(
          autofocus: true,
          onKeyEvent: (node, e) => shortcuts.onFocusKey(node, e),
          child: Row(
            children: [
              TextButton(onPressed: () {}, child: const Text('one')),
              TextButton(onPressed: () {}, child: const Text('two')),
            ],
          ),
        ),
      ),
    );
    shortcuts.register();
    addTearDown(shortcuts.unregister);
    await tester.pump();
    final before = FocusManager.instance.primaryFocus;

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();

    expect(FocusManager.instance.primaryFocus, same(before));
  });
}
