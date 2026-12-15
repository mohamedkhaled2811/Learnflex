import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/library/data/library_api_repository.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/domain/entities/video_folder.dart';
import 'package:learnflex/features/library/presentation/cubit/library_cubit.dart';
import 'package:learnflex/features/library/presentation/cubit/library_state.dart';
import 'package:learnflex/features/library/presentation/library_screen.dart';
import 'package:learnflex/features/library/presentation/widgets/folder_card.dart';
import 'package:learnflex/features/library/presentation/widgets/hero_video_preview.dart';
import 'package:learnflex/features/library/presentation/widgets/hover_preview_frame.dart';
import 'package:learnflex/features/library/presentation/widgets/video_card.dart';
import 'package:learnflex/features/profiles/data/profiles_api_repository.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/settings/domain/repositories/media_folder_repository.dart';
import 'package:learnflex/features/settings/domain/usecases/add_media_folder.dart';
import 'package:learnflex/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/settings_wire.dart';

/// A stand-in preview engine, as in the hero preview test: records what
/// the frame asked of it and lets the test drive its streams.
class FakeHoverPlayback implements FramesReadyPlayback {
  final _positions = StreamController<Duration>.broadcast();
  final _frames = StreamController<bool>.broadcast();
  final _failures = StreamController<Object>.broadcast();

  String? openedPath;
  Duration? openedStart;
  Duration? openedEnd;
  bool? openedPlaying;
  bool disposed = false;

  /// Every path passed to [open], in order.
  final opens = <String>[];

  /// Every [setPlaying] argument, in order.
  final playingCalls = <bool>[];

  /// Every [seek] target, in order.
  final seeks = <Duration>[];

  /// Whether the engine is currently playing, as the real one would be:
  /// [open] applies its `playing` argument when it completes, and
  /// [setPlaying] toggles it.
  bool isPlaying = false;

  /// How many times [dispose] was called; the real engine throws on a
  /// second dispose, so this fake does too.
  int disposeCount = 0;

  /// When set, the first [open] records its call then waits for this
  /// completer, so a test can finish it late, after the hover moved on.
  Completer<void>? openHold;

  /// Per-path [open] holds: an [open] of a path listed here records its
  /// call, then waits for that path's completer — the held load of a
  /// switch the pointer has already moved past.
  final openHoldsByPath = <String, Completer<void>>{};

  /// When set, [seek] waits for this completer before completing.
  Completer<void>? seekHold;

  /// When true, [seek] throws once its hold releases.
  bool seekThrows = false;

  int _openCalls = 0;

  /// Models the real engine's cold-start race: media_kit's native video
  /// controller subscribes to mpv `video-params` only once its async
  /// creation reaches construction (after handle/decoder queries), and
  /// that stream is broadcast with no replay. An `open` issued before
  /// `video()` was ever built can therefore lose the first params event
  /// permanently for that open — no frames ever present. `prepare()`
  /// (awaiting controller readiness, as the real impl does via
  /// `VideoController.platform`) closes the gap by waiting until
  /// `video()` has been built at least once.
  bool _videoCalled = false;
  bool _paramsLost = false;
  final _controllerGate = Completer<void>();

  @override
  Future<void> prepare() async {
    if (!_videoCalled) await _controllerGate.future;
  }

  @override
  Stream<Duration> get position => _positions.stream;

  @override
  Stream<Duration> get duration => const Stream<Duration>.empty();

  @override
  Stream<bool> get completed => const Stream<bool>.empty();

  @override
  Stream<bool> get framesReady => _frames.stream;

  @override
  Stream<Object> get errors => _failures.stream;

  @override
  Future<void> open(
    String path, {
    required Duration startAt,
    Duration? endAt,
    required bool playing,
  }) async {
    opens.add(path);
    openedPath = path;
    openedStart = startAt;
    openedEnd = endAt;
    openedPlaying = playing;
    _paramsLost = !_videoCalled;
    _openCalls++;
    final pathHold = openHoldsByPath[path];
    if (pathHold != null) {
      await pathHold.future;
    } else {
      final hold = openHold;
      if (hold != null && _openCalls == 1) await hold.future;
    }
    isPlaying = playing;
  }

  @override
  Future<void> setPlaying(bool playing) async {
    playingCalls.add(playing);
    isPlaying = playing;
  }

  @override
  Future<void> seek(Duration to) async {
    seeks.add(to);
    final hold = seekHold;
    seekHold = null;
    final shouldThrow = seekThrows;
    seekThrows = false;
    if (hold != null) await hold.future;
    if (shouldThrow) throw StateError('seek failed');
  }

  @override
  Widget video(BuildContext context) {
    _videoCalled = true;
    if (!_controllerGate.isCompleted) _controllerGate.complete();
    return const SizedBox.expand(key: Key('fake-hover-video'));
  }

  @override
  Future<void> dispose() async {
    disposeCount++;
    if (disposed) throw StateError('disposed twice');
    disposed = true;
    await _positions.close();
    await _frames.close();
    await _failures.close();
  }

  void emitPosition(Duration at) => _positions.add(at);

  void emitFrames() {
    if (_paramsLost) return;
    _frames.add(true);
  }

  /// The engine's frames signal drops (zeroed video-params, as a
  /// stop-on-open emits): readiness earned from it must not carry over.
  void emitNoFrames() => _frames.add(false);

  void emitError() => _failures.add(StateError('cannot play'));
}

/// A plain engine with no frames signal: the frame falls back to
/// position alone, and the same load/seek announcements apply.
class FakePlainHoverPlayback implements HeroPreviewPlayback {
  final _positions = StreamController<Duration>.broadcast();
  final opens = <String>[];
  bool disposed = false;

  @override
  Stream<Duration> get position => _positions.stream;
  @override
  Stream<Duration> get duration => const Stream<Duration>.empty();
  @override
  Stream<bool> get completed => const Stream<bool>.empty();
  @override
  Stream<Object> get errors => const Stream<Object>.empty();
  @override
  Future<void> open(
    String path, {
    required Duration startAt,
    Duration? endAt,
    required bool playing,
  }) async {
    opens.add(path);
  }

  @override
  Future<void> setPlaying(bool playing) async {}
  @override
  Future<void> seek(Duration to) async {}
  @override
  Widget video(BuildContext context) =>
      const SizedBox.expand(key: Key('fake-plain-video'));
  @override
  Future<void> dispose() async {
    disposed = true;
  }

  void emitPosition(Duration at) => _positions.add(at);
}

void main() {
  Future<(List<FakeHoverPlayback>, HoverPreviewController)> pumpFrame(
    WidgetTester tester, {
    String path = '/v/film.mkv',
    Duration position = const Duration(seconds: 95),
    List<FakeHoverPlayback>? created,
    HoverPreviewController? controller,
    void Function(FakeHoverPlayback)? onCreate,
  }) async {
    final fakes = created ?? <FakeHoverPlayback>[];
    final shared =
        controller ??
        HoverPreviewController(() {
          final fake = FakeHoverPlayback();
          onCreate?.call(fake);
          fakes.add(fake);
          return fake;
        });
    tester.view
      ..physicalSize = const Size(1200, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 300,
            height: 200,
            child: HoverPreviewFrame(
              path: path,
              position: position,
              duration: const Duration(seconds: 600),
              controller: shared,
              child: const ColoredBox(
                key: Key('still'),
                color: Color(0xFF000000),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return (fakes, shared);
  }

  /// Pumps a row of hover frames sharing one controller/engine, one per
  /// (path, saved position) pair; returns the created fakes and controller.
  Future<(List<FakeHoverPlayback>, HoverPreviewController)> pumpCards(
    WidgetTester tester,
    List<(String, Duration)> cards, {
    void Function(FakeHoverPlayback)? onCreate,
  }) async {
    final created = <FakeHoverPlayback>[];
    final controller = HoverPreviewController(() {
      final fake = FakeHoverPlayback();
      onCreate?.call(fake);
      created.add(fake);
      return fake;
    });
    tester.view
      ..physicalSize = const Size(1600, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: Row(
            children: [
              for (var i = 0; i < cards.length; i++)
                SizedBox(
                  width: 300,
                  height: 200,
                  child: HoverPreviewFrame(
                    path: cards[i].$1,
                    position: cards[i].$2,
                    duration: const Duration(seconds: 600),
                    controller: controller,
                    child: ColoredBox(
                      key: Key('still-$i'),
                      color: const Color(0xFF000000),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    return (created, controller);
  }

  /// The snippet layer's opacity inside the frame wrapping the still
  /// [stillKey]: 1 only when that card's snippet is actually shown.
  double cardOpacityOf(WidgetTester tester, String stillKey) {
    final frame = find.ancestor(
      of: find.byKey(Key(stillKey)),
      matching: find.byType(HoverPreviewFrame),
    );
    return tester
        .widget<AnimatedOpacity>(
          find.descendant(of: frame, matching: find.byType(AnimatedOpacity)),
        )
        .opacity;
  }

  /// Drives a frames presentation the way the real engine pair does: the
  /// frames signal (video-params) and then a playback position, in that
  /// order.
  Future<void> presentFrames(
    WidgetTester tester,
    FakeHoverPlayback engine,
  ) async {
    engine.emitFrames();
    await tester.pump();
    engine.emitPosition(const Duration(seconds: 86));
    engine.emitPosition(const Duration(seconds: 87));
    await tester.pump();
    await tester.pump();
  }

  Future<TestGesture> enter(WidgetTester tester) async {
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.addPointer(location: const Offset(1000, 700));
    await tester.pump();
    await gesture.moveTo(const Offset(150, 100));
    await tester.pump();
    return gesture;
  }

  Future<void> moveTo(
    WidgetTester tester,
    TestGesture gesture,
    Offset at,
  ) async {
    await gesture.moveTo(at);
    await tester.pump();
  }

  Future<void> leave(WidgetTester tester, TestGesture gesture) =>
      moveTo(tester, gesture, const Offset(1000, 700));

  testWidgets('no engine before the debounce, then a snippet like the hero’s', (
    tester,
  ) async {
    final (created, controller) = await pumpFrame(tester);
    final gesture = await enter(tester);

    await tester.pump(const Duration(milliseconds: 300));
    expect(created, isEmpty);
    expect(find.byKey(const Key('still')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump();
    expect(created, hasLength(1));
    final fake = created.single;
    expect(fake.openedPath, '/v/film.mkv');
    expect(fake.openedStart, const Duration(seconds: 85));
    expect(fake.openedEnd, const Duration(seconds: 115));
    expect(fake.openedPlaying, isTrue);
    expect(fake.isPlaying, isTrue);
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);
    expect(find.byKey(const Key('still')), findsOneWidget);

    // Position alone does not fade the snippet in: frames must arrive.
    fake.emitPosition(const Duration(seconds: 86));
    fake.emitPosition(const Duration(seconds: 87));
    await tester.pump();
    await tester.pump();
    AnimatedOpacity opacityNow() => tester.widget(find.byType(AnimatedOpacity));
    expect(opacityNow().opacity, 0);

    fake.emitFrames();
    await tester.pump();
    await tester.pump();
    expect(opacityNow().opacity, 1);
    await leave(tester, gesture);
    await tester.pump();
    expect(fake.disposeCount, 0);
    expect(fake.playingCalls.last, isFalse);
    expect(find.byKey(const Key('fake-hover-video')), findsNothing);
    expect(find.byKey(const Key('still')), findsOneWidget);

    controller.dispose();
    expect(fake.disposeCount, 1);
  });

  testWidgets('leaving before the debounce creates no engine', (tester) async {
    final (created, _) = await pumpFrame(tester);
    final gesture = await enter(tester);

    await tester.pump(const Duration(milliseconds: 100));
    await leave(tester, gesture);
    await tester.pump(const Duration(milliseconds: 500));

    expect(created, isEmpty);
    expect(find.byKey(const Key('still')), findsOneWidget);
  });

  testWidgets(
    'a rapid sweep reuses the one engine and leaves nothing playing',
    (tester) async {
      final (created, controller) = await pumpFrame(tester);
      final gesture = await enter(tester);

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(created, hasLength(1));
      expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

      await leave(tester, gesture);
      await tester.pump();
      expect(created.single.disposeCount, 0);
      expect(created.single.playingCalls.last, isFalse);
      expect(find.byKey(const Key('fake-hover-video')), findsNothing);

      await gesture.moveTo(const Offset(150, 100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(created, hasLength(1));
      // Same file as currently loaded: seek inside it, no re-open.
      expect(created.single.opens, ['/v/film.mkv']);
      expect(created.single.seeks, [const Duration(seconds: 85)]);
      expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

      await leave(tester, gesture);
      await tester.pump();
      expect(created.single.disposeCount, 0);
      expect(created.single.playingCalls.last, isFalse);
      expect(find.byKey(const Key('still')), findsOneWidget);

      controller.dispose();
      expect(created.single.disposeCount, 1);
    },
  );

  testWidgets(
    'a snippet that cannot play falls back to the still, then retries',
    (tester) async {
      final (created, controller) = await pumpFrame(tester);
      final gesture = await enter(tester);

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(created, hasLength(1));
      expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

      created.single.emitError();
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const Key('fake-hover-video')), findsNothing);
      expect(find.byKey(const Key('still')), findsOneWidget);
      expect(created.single.disposeCount, 0);

      // The next hover retries on the same engine and can play.
      await leave(tester, gesture);
      await tester.pump();
      await gesture.moveTo(const Offset(150, 100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(created, hasLength(1));
      expect(created.single.opens, hasLength(1));
      expect(created.single.seeks, [const Duration(seconds: 85)]);
      created.single.emitFrames();
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

      await leave(tester, gesture);
      await tester.pump();
      controller.dispose();
      expect(created.single.disposeCount, 1);
    },
  );

  testWidgets('a hovered grid card plays its snippet', (tester) async {
    final created = <FakeHoverPlayback>[];
    final controller = HoverPreviewController(() {
      final fake = FakeHoverPlayback();
      created.add(fake);
      return fake;
    });
    tester.view
      ..physicalSize = const Size(1200, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 320,
            child: VideoCard(
              video: const LibraryVideo(
                path: '/v/film.mkv',
                file: 'film.mkv',
                title: 'Film.2025.1080p.WEB-DL',
                duration: Duration(seconds: 600),
                position: Duration(seconds: 95),
              ),
              index: 0,
              onOpen: () {},
              hoverController: controller,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('10:00'), findsOneWidget);

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.addPointer(location: const Offset(1000, 700));
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.byType(FrameStill).first));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(created, hasLength(1));
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);
    expect(find.text('10:00'), findsOneWidget);

    await gesture.moveTo(const Offset(1000, 700));
    await tester.pump();
    expect(created.single.disposeCount, 0);
    expect(created.single.playingCalls.last, isFalse);
    expect(find.byType(FrameStill), findsOneWidget);

    controller.dispose();
    expect(created.single.disposeCount, 1);
  });

  testWidgets('a stale open finishing late does not stop its successor', (
    tester,
  ) async {
    final pendingOpen = Completer<void>();
    var first = true;
    final (created, controller) = await pumpFrame(
      tester,
      onCreate: (fake) {
        if (first) {
          fake.openHold = pendingOpen;
          first = false;
        }
      },
    );
    final gesture = await enter(tester);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(1));
    expect(created.single.openedPath, '/v/film.mkv');

    // Leave while the first open is still pending, then hover again.
    // Switches are serialized: the second hover's switch queues behind
    // the pending first open, so no second open is issued while the
    // first is in flight. The first open then completes (superseded):
    // it claims the loaded path the successor seeks inside, and the
    // successor plays — the stale completion must not stop it.
    await leave(tester, gesture);
    await tester.pump();
    await gesture.moveTo(const Offset(150, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(1));
    expect(created.single.opens, hasLength(1));

    pendingOpen.complete();
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(created.single.opens, hasLength(1));
    expect(created.single.seeks, [const Duration(seconds: 85)]);
    created.single.emitFrames();
    created.single.emitPosition(const Duration(seconds: 86));
    created.single.emitPosition(const Duration(seconds: 87));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);
    expect(created.single.disposeCount, 0);
    expect(tester.takeException(), isNull);

    await leave(tester, gesture);
    await tester.pump();
    expect(created.single.playingCalls.last, isFalse);
    controller.dispose();
    expect(created.single.disposeCount, 1);
  });

  testWidgets(
    'exiting during a pending open keeps the shared engine for reuse',
    (tester) async {
      final pendingOpen = Completer<void>();
      final (created, controller) = await pumpFrame(
        tester,
        onCreate: (fake) => fake.openHold = pendingOpen,
      );
      final gesture = await enter(tester);

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(created, hasLength(1));
      expect(created.single.openedPath, '/v/film.mkv');

      await leave(tester, gesture);
      await tester.pump();
      expect(created.single.disposeCount, 0);
      expect(find.byKey(const Key('still')), findsOneWidget);
      expect(find.byKey(const Key('fake-hover-video')), findsNothing);

      pendingOpen.complete();
      await tester.pump();
      await tester.pump();
      expect(created.single.disposeCount, 0);
      expect(created.single.playingCalls.last, isFalse);
      expect(find.byKey(const Key('still')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // The engine is still usable: the next hover seeks inside the
      // loaded file and plays.
      await gesture.moveTo(const Offset(150, 100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(created, hasLength(1));
      expect(created.single.opens, hasLength(1));
      expect(created.single.seeks, [const Duration(seconds: 85)]);
      created.single.emitFrames();
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

      await leave(tester, gesture);
      await tester.pump();
      controller.dispose();
      expect(created.single.disposeCount, 1);
    },
  );

  testWidgets('a path change under the pointer restarts for the new file', (
    tester,
  ) async {
    final (created, controller) = await pumpFrame(tester, path: '/v/a.mkv');
    final gesture = await enter(tester);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(1));
    expect(created.single.openedPath, '/v/a.mkv');
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

    // The same slot rebuilds with another file; the pointer never moved.
    await pumpFrame(
      tester,
      path: '/v/b.mkv',
      created: created,
      controller: controller,
    );
    await tester.pump();
    expect(created.single.disposeCount, 0);
    expect(created.single.playingCalls.last, isFalse);
    expect(find.byKey(const Key('fake-hover-video')), findsNothing);

    await tester.pump(const Duration(milliseconds: 300));
    expect(created.single.opens, ['/v/a.mkv']);

    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump();
    expect(created, hasLength(1));
    expect(created.single.opens, ['/v/a.mkv', '/v/b.mkv']);
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

    await leave(tester, gesture);
    await tester.pump();
    controller.dispose();
    expect(created.single.disposeCount, 1);
  });

  testWidgets('a stream error while opening fails once and stays failed; a '
      'stale seek error after a switch spares the successor', (tester) async {
    final pendingOpen = Completer<void>();
    var first = true;
    final (created, controller) = await pumpFrame(
      tester,
      onCreate: (fake) {
        if (first) {
          fake.openHold = pendingOpen;
          first = false;
        }
      },
    );
    final gesture = await enter(tester);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(1));
    final engine = created.single;

    // The engine errors on its stream while its open is still pending:
    // the still stays, nothing shows, and the shared engine survives.
    engine.emitError();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('still')), findsOneWidget);
    expect(find.byKey(const Key('fake-hover-video')), findsNothing);
    expect(engine.disposeCount, 0);

    // The open then succeeds: no resurrection on the failed hover.
    pendingOpen.complete();
    await tester.pump();
    await tester.pump();
    expect(engine.disposeCount, 0);
    expect(find.byKey(const Key('still')), findsOneWidget);
    expect(find.byKey(const Key('fake-hover-video')), findsNothing);
    expect(tester.takeException(), isNull);

    // Hover again on the same engine; make its loop seek hang, then fail
    // it late, after the next hover has taken the engine over.
    await leave(tester, gesture);
    await tester.pump();
    await gesture.moveTo(const Offset(150, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(1));
    expect(engine.opens, hasLength(1));
    expect(engine.seeks, [const Duration(seconds: 85)]);
    final pendingSeek = Completer<void>();
    engine.seekHold = pendingSeek;
    engine.seekThrows = true;
    engine.emitPosition(const Duration(seconds: 116));
    await tester.pump();
    await tester.pump();

    await leave(tester, gesture);
    await tester.pump();
    await gesture.moveTo(const Offset(150, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(1));
    expect(engine.opens, hasLength(1));
    expect(engine.seeks, hasLength(3));
    engine.emitFrames();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

    // The superseded hover's seek now fails late: it must not stop or
    // fail the current snippet on the shared engine.
    pendingSeek.complete();
    await tester.pump();
    await tester.pump();
    expect(engine.disposeCount, 0);
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await leave(tester, gesture);
    await tester.pump();
    expect(engine.playingCalls.last, isFalse);
    controller.dispose();
    expect(engine.disposeCount, 1);
  });

  testWidgets('frames gate the snippet, late frames fade in, no stall poison', (
    tester,
  ) async {
    final (created, controller) = await pumpFrame(tester);
    final gesture = await enter(tester);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(1));
    final engine = created.single;
    AnimatedOpacity opacityNow() => tester.widget(find.byType(AnimatedOpacity));

    // (a) Position arrives but no frames: the layer stays hidden and the
    // still shows — never black.
    engine.emitPosition(const Duration(seconds: 86));
    engine.emitPosition(const Duration(seconds: 87));
    await tester.pump();
    await tester.pump();
    expect(opacityNow().opacity, 0);
    expect(find.byKey(const Key('still')), findsOneWidget);

    // (b) Frames arrive: the snippet fades in.
    engine.emitFrames();
    await tester.pump();
    await tester.pump();
    expect(opacityNow().opacity, 1);
    expect(engine.disposeCount, 0);

    await leave(tester, gesture);
    await tester.pump();
    expect(engine.playingCalls.last, isFalse);

    // (c) A slow first frame on a NEW path: past any stall deadline the
    // still simply stays (no failure disposal); frames arriving late
    // still fade in.
    await pumpFrame(
      tester,
      path: '/v/other.mkv',
      created: created,
      controller: controller,
    );
    await gesture.moveTo(const Offset(150, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(1));
    expect(engine.opens, ['/v/film.mkv', '/v/other.mkv']);
    engine.emitPosition(const Duration(seconds: 86));
    engine.emitPosition(const Duration(seconds: 87));
    await tester.pump();
    await tester.pump();
    expect(opacityNow().opacity, 0);

    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pump();
    expect(opacityNow().opacity, 0);
    expect(find.byKey(const Key('still')), findsOneWidget);
    expect(engine.disposeCount, 0);
    expect(tester.takeException(), isNull);

    engine.emitFrames();
    await tester.pump();
    await tester.pump();
    expect(opacityNow().opacity, 1);

    // (d) That slow hover does not poison the next one: re-hovering the
    // same (now presenting) file seeks inside it and needs no new
    // frames emission — the frames half carries over the same-path
    // seek — but it presents only once a position lands at the new
    // place, never on the pre-seek frame.
    await leave(tester, gesture);
    await tester.pump();
    await gesture.moveTo(const Offset(150, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(1));
    expect(engine.opens, hasLength(2));
    expect(engine.seeks, [const Duration(seconds: 85)]);
    await tester.pump();
    await tester.pump();
    expect(opacityNow().opacity, 0);
    engine.emitPosition(const Duration(seconds: 86));
    engine.emitPosition(const Duration(seconds: 87));
    await tester.pump();
    await tester.pump();
    expect(opacityNow().opacity, 1);
    expect(engine.disposeCount, 0);

    await leave(tester, gesture);
    await tester.pump();
    controller.dispose();
    expect(engine.disposeCount, 1);
  });

  testWidgets('sequential hovers across cards reuse one shared engine', (
    tester,
  ) async {
    final created = <FakeHoverPlayback>[];
    final controller = HoverPreviewController(() {
      final fake = FakeHoverPlayback();
      created.add(fake);
      return fake;
    });
    tester.view
      ..physicalSize = const Size(1200, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget card(String path, String key) => SizedBox(
      width: 300,
      height: 200,
      child: HoverPreviewFrame(
        path: path,
        position: const Duration(seconds: 95),
        duration: const Duration(seconds: 600),
        controller: controller,
        child: ColoredBox(key: Key(key), color: const Color(0xFF000000)),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: Row(
            children: [
              card('/v/a.mkv', 'still-a'),
              card('/v/b.mkv', 'still-b'),
              card('/v/c.mkv', 'still-c'),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.addPointer(location: const Offset(1000, 700));
    await tester.pump();

    Future<void> settleHover(Offset at) async {
      await gesture.moveTo(at);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
    }

    // First settled hover builds the one engine.
    await settleHover(const Offset(150, 100));
    expect(created, hasLength(1));
    expect(created.single.opens, ['/v/a.mkv']);
    expect(created.single.openedStart, const Duration(seconds: 85));
    created.single.emitFrames();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

    // Second card: same engine, re-opened on its file; first still back.
    await settleHover(const Offset(450, 100));
    expect(created, hasLength(1));
    expect(created.single.opens, ['/v/a.mkv', '/v/b.mkv']);
    expect(created.single.openedStart, const Duration(seconds: 85));
    expect(created.single.openedEnd, const Duration(seconds: 115));
    expect(created.single.playingCalls, contains(false));
    created.single.emitFrames();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

    // Third card likewise; still exactly one engine ever created.
    await settleHover(const Offset(750, 100));
    expect(created, hasLength(1));
    expect(created.single.opens, ['/v/a.mkv', '/v/b.mkv', '/v/c.mkv']);
    expect(created.single.openedStart, const Duration(seconds: 85));
    expect(created.single.openedEnd, const Duration(seconds: 115));
    expect(created.single.disposeCount, 0);

    // A rapid sweep settles nowhere: no further opens, nothing playing.
    await moveTo(tester, gesture, const Offset(150, 100));
    await tester.pump(const Duration(milliseconds: 50));
    await moveTo(tester, gesture, const Offset(450, 100));
    await tester.pump(const Duration(milliseconds: 50));
    await moveTo(tester, gesture, const Offset(750, 100));
    await tester.pump(const Duration(milliseconds: 50));
    await leave(tester, gesture);
    await tester.pump(const Duration(milliseconds: 500));
    expect(created.single.opens, hasLength(3));
    expect(created.single.playingCalls.last, isFalse);
    expect(find.byKey(const Key('fake-hover-video')), findsNothing);
    expect(tester.takeException(), isNull);

    // Unmounting the cards does not dispose the shared engine; the
    // owner's dispose does, exactly once.
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.pump();
    expect(created.single.disposeCount, 0);
    controller.dispose();
    controller.dispose();
    expect(created.single.disposeCount, 1);
  });

  testWidgets('unmounting during a pending open pauses on completion', (
    tester,
  ) async {
    final pendingOpen = Completer<void>();
    final (created, controller) = await pumpFrame(
      tester,
      onCreate: (fake) => fake.openHold = pendingOpen,
    );
    final gesture = await enter(tester);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(1));
    final engine = created.single;
    expect(engine.opens, ['/v/film.mkv']);

    // Unmount the frame while its open is still in flight.
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.pump();
    expect(engine.isPlaying, isFalse);

    // The open lands now (playing:true) — it must be paused again, not
    // left playing unseen next to the resumed hero.
    pendingOpen.complete();
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(engine.isPlaying, isFalse);
    expect(engine.playingCalls.last, isFalse);
    expect(engine.disposeCount, 0);
    expect(tester.takeException(), isNull);

    controller.dispose();
    expect(engine.disposeCount, 1);
    await gesture.removePointer();
  });

  testWidgets(
    'a stale loop seek succeeding late does not disturb its successor',
    (tester) async {
      final (created, controller) = await pumpFrame(tester);
      final gesture = await enter(tester);

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(created, hasLength(1));
      final engine = created.single;
      engine.emitFrames();
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

      // Loop: position past the window starts a seek that hangs.
      final pendingSeek = Completer<void>();
      engine.seekHold = pendingSeek;
      engine.emitPosition(const Duration(seconds: 116));
      await tester.pump();
      await tester.pump();
      expect(engine.seeks, [const Duration(seconds: 85)]);

      // Leave and re-hover the same card on the same engine: successor
      // token opens and plays.
      await leave(tester, gesture);
      await tester.pump();
      await gesture.moveTo(const Offset(150, 100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(created, hasLength(1));
      expect(engine.opens, hasLength(1));
      expect(engine.isPlaying, isTrue);
      engine.emitFrames();
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);
      final callsBefore = List<bool>.of(engine.playingCalls);

      // The stale seek now succeeds late: no second seek, no play toggle,
      // successor keeps playing.
      pendingSeek.complete();
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(engine.seeks, hasLength(2));
      expect(engine.playingCalls, callsBefore);
      expect(engine.isPlaying, isTrue);
      expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);
      expect(engine.disposeCount, 0);
      expect(tester.takeException(), isNull);

      await leave(tester, gesture);
      await tester.pump();
      expect(engine.isPlaying, isFalse);
      controller.dispose();
      expect(engine.disposeCount, 1);
    },
  );

  testWidgets(
    'the hero keeps playing while card snippets play on their own engine',
    (tester) async {
      final created = <FakeHoverPlayback>[];
      final sidecar = _MockSidecar();
      final folders = _MockFolders();
      when(() => sidecar.send(any(), any(), any())).thenAnswer((i) async {
        final path = i.positionalArguments[1] as String;
        if (path == '/profiles') {
          return {
            'profiles': [
              {
                'id': 1,
                'name': 'Mohamed',
                'native_lang': 'ar',
                'target_lang': 'en',
                'level': 'B1',
              },
            ],
            'active_id': 1,
          };
        }
        if (path == '/settings') return settingsWire();
        if (path == '/library') return _heroPauseWire;
        return <String, dynamic>{};
      });
      tester.view
        ..physicalSize = const Size(1440, 1000)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (_) =>
                  ProfilesCubit(ProfilesApiRepository(sidecar))..load(),
            ),
            BlocProvider(
              create: (_) => LibraryCubit(
                LibraryApiRepository(sidecar),
                AddMediaFolder(folders),
              ),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: LibraryScreen(
              createHeroPreview: () {
                final fake = FakeHoverPlayback();
                created.add(fake);
                return fake;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Only the hero engine exists before any hover, and it is playing.
      expect(created, hasLength(1));
      final hero = created.single;
      expect(hero.isPlaying, isTrue);
      expect(hero.openedPath, '/v/Show/S01E02.mkv');
      hero.emitFrames();
      await tester.pump();
      await tester.pump();

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(gesture.removePointer);
      await gesture.addPointer(location: const Offset(720, 500));
      await tester.pump();
      await gesture.moveTo(
        tester.getCenter(
          find
              .descendant(
                of: find.byType(VideoCard).first,
                matching: find.byType(FrameStill),
              )
              .first,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();

      // Visibility is asserted through AnimatedOpacity values here: in
      // this integration test that widget's value is the observable
      // "snippet/hero picture shown vs still/glow" state, not a style
      // check.
      double heroOpacity() => tester
          .widget<AnimatedOpacity>(
            find.descendant(
              of: find.byType(HeroVideoPreview),
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .opacity;
      double cardOpacity(int i) => tester
          .widget<AnimatedOpacity>(
            find.descendant(
              of: find.byType(VideoCard).at(i),
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .opacity;

      // The settled hover built its own (second) engine, opened on the
      // card's file; the hero's engine is untouched and keeps playing.
      // New path: the snippet stays hidden until frames arrive.
      expect(created, hasLength(2));
      final hover = created[1];
      expect(hover.opens, ['/v/Show/S01E01.mkv']);
      expect(hero.opens, ['/v/Show/S01E02.mkv']);
      expect(hero.isPlaying, isTrue);
      expect(hero.playingCalls, isEmpty);
      expect(heroOpacity(), 1);
      expect(cardOpacity(0), 0);
      hover.emitFrames();
      hover.emitPosition(const Duration(seconds: 1));
      hover.emitPosition(const Duration(seconds: 2));
      await tester.pump();
      await tester.pump();
      expect(cardOpacity(0), 1);
      expect(heroOpacity(), 1);
      expect(hero.playingCalls, isEmpty);

      // Leaving pauses only the hover engine; the hero never stopped.
      await gesture.moveTo(const Offset(720, 500));
      await tester.pump();
      await tester.pump();
      expect(hover.playingCalls.last, isFalse);
      expect(hero.playingCalls, isEmpty);
      expect(hero.isPlaying, isTrue);
      expect(heroOpacity(), 1);

      // Hovering the resume card itself: same file already loaded, so the
      // snippet seeks inside it (saved −10s) instead of re-opening — the
      // sequence that used to stay dark beside the hero's paused copy.
      await gesture.removePointer();
      final resumeGesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(resumeGesture.removePointer);
      await resumeGesture.addPointer(
        location: tester.getCenter(
          find
              .descendant(
                of: find.byType(VideoCard).at(1),
                matching: find.byType(FrameStill),
              )
              .first,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      // The resume snippet plays on the hover engine (opened at the
      // saved position −10s) while the hero engine keeps playing the
      // same file untouched.
      expect(created, hasLength(2));
      expect(hover.opens, ['/v/Show/S01E01.mkv', '/v/Show/S01E02.mkv']);
      expect(hover.openedStart, const Duration(seconds: 1824));
      expect(hero.opens, ['/v/Show/S01E02.mkv']);
      expect(hero.playingCalls, isEmpty);
      expect(hero.isPlaying, isTrue);
      expect(cardOpacity(1), 0);
      hover.emitFrames();
      hover.emitPosition(const Duration(seconds: 1825));
      hover.emitPosition(const Duration(seconds: 1826));
      await tester.pump();
      await tester.pump();
      expect(cardOpacity(1), 1);
      expect(heroOpacity(), 1);

      // Leaving pauses only the hover engine; hero never stopped.
      await resumeGesture.moveTo(const Offset(720, 500));
      await tester.pump();
      await tester.pump();
      expect(hover.playingCalls.last, isFalse);
      expect(hero.playingCalls, isEmpty);
      expect(hero.isPlaying, isTrue);
      expect(heroOpacity(), 1);

      // Leaving the screen disposes each engine exactly once.
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pump();
      expect(hero.disposeCount, 1);
      expect(hover.disposeCount, 1);
    },
  );

  testWidgets('the click cursor covers folder chips and grid cards alike', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(1400, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // TestGesture's default pointer/device identifier is 1.
    MouseCursor? activeCursor() =>
        tester.binding.mouseTracker.debugDeviceActiveCursor(1);

    // Folder-row chips (more videos than fit its row).
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 1200,
            child: FolderCard(
              folder: VideoFolder(
                path: '/v/Show',
                names: const ['Show'],
                videos: [
                  for (var i = 1; i <= 10; i++)
                    LibraryVideo(
                      path: '/v/Show/v$i.mkv',
                      file: 'v$i.mkv',
                      title: 'v$i',
                      duration: const Duration(seconds: 600),
                    ),
                ],
              ),
              index: 0,
              filter: LibraryFilter.all,
              onOpen: () {},
              onPlay: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.addPointer(location: const Offset(1300, 850));
    await tester.pump();
    await gesture.moveTo(
      tester.getCenter(
        find
            .descendant(
              of: find.byType(FolderCard),
              matching: find.byType(FrameStill),
            )
            .first,
      ),
    );
    await tester.pump();
    expect(activeCursor(), SystemMouseCursors.click);

    await gesture.moveTo(tester.getCenter(find.text('v1').first));
    await tester.pump();
    expect(activeCursor(), SystemMouseCursors.click);

    // Loose grid VideoCard.
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 320,
            child: VideoCard(
              video: LibraryVideo(
                path: '/v/film.mkv',
                file: 'film.mkv',
                title: 'Film.2025.1080p.WEB-DL',
                duration: Duration(seconds: 600),
                position: Duration(seconds: 95),
              ),
              index: 0,
              onOpen: _noop,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.byType(FrameStill).first));
    await tester.pump();
    expect(activeCursor(), SystemMouseCursors.click);

    await gesture.moveTo(tester.getCenter(find.text('Film').first));
    await tester.pump();
    expect(activeCursor(), SystemMouseCursors.click);
  });

  testWidgets('the first settled hover after launch plays (cold start)', (
    tester,
  ) async {
    final (created, controller) = await pumpFrame(tester);
    final gesture = await enter(tester);

    // Abandon a first approach before it settles: no engine is created.
    await tester.pump(const Duration(milliseconds: 300));
    await leave(tester, gesture);
    await tester.pump(const Duration(milliseconds: 400));
    expect(created, isEmpty);

    // First SETTLED hover of this launch: must open, reach frames and
    // become visible — the cold-start regression made exactly this die.
    await gesture.moveTo(const Offset(150, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(1));
    final engine = created.single;
    expect(engine.opens, ['/v/film.mkv']);
    expect(engine.isPlaying, isTrue);
    engine.emitFrames();
    engine.emitPosition(const Duration(seconds: 86));
    engine.emitPosition(const Duration(seconds: 87));
    await tester.pump();
    await tester.pump();
    final opacity = tester.widget<AnimatedOpacity>(
      find.byType(AnimatedOpacity),
    );
    expect(opacity.opacity, 1);
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

    // Leave + re-hover the same card: seek path, still visible.
    await leave(tester, gesture);
    await tester.pump();
    await gesture.moveTo(const Offset(150, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(1));
    expect(engine.seeks, [const Duration(seconds: 85)]);
    engine.emitFrames();
    engine.emitPosition(const Duration(seconds: 86));
    engine.emitPosition(const Duration(seconds: 87));
    await tester.pump();
    await tester.pump();
    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
      1,
    );

    await leave(tester, gesture);
    await tester.pump();
    controller.dispose();
    expect(engine.disposeCount, 1);
  });

  testWidgets('cold start on a resume-position first hover plays', (
    tester,
  ) async {
    final (created, controller) = await pumpFrame(
      tester,
      path: '/v/Show/S01E02.mkv',
      position: const Duration(seconds: 1834),
    );
    final gesture = await enter(tester);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(1));
    final engine = created.single;
    expect(engine.opens, ['/v/Show/S01E02.mkv']);
    expect(engine.openedStart, const Duration(seconds: 1824));
    engine.emitFrames();
    engine.emitPosition(const Duration(seconds: 1825));
    engine.emitPosition(const Duration(seconds: 1826));
    await tester.pump();
    await tester.pump();
    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
      1,
    );

    await leave(tester, gesture);
    await tester.pump();
    controller.dispose();
    expect(engine.disposeCount, 1);
  });

  testWidgets('cold start on a folder-chip first hover plays', (tester) async {
    tester.view
      ..physicalSize = const Size(1400, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final created = <FakeHoverPlayback>[];
    final controller = HoverPreviewController(() {
      final fake = FakeHoverPlayback();
      created.add(fake);
      return fake;
    });
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 1200,
            child: FolderCard(
              folder: VideoFolder(
                path: '/v/Show',
                names: const ['Show'],
                videos: [
                  for (var i = 1; i <= 10; i++)
                    LibraryVideo(
                      path: '/v/Show/v$i.mkv',
                      file: 'v$i.mkv',
                      title: 'v$i',
                      duration: const Duration(seconds: 600),
                    ),
                ],
              ),
              index: 0,
              filter: LibraryFilter.all,
              onOpen: () {},
              onPlay: (_) {},
              hoverController: controller,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(created, isEmpty);

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.addPointer(location: const Offset(1300, 850));
    await tester.pump();
    await gesture.moveTo(
      tester.getCenter(
        find
            .descendant(
              of: find.byType(FolderCard),
              matching: find.byType(FrameStill),
            )
            .first,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(1));
    expect(created.single.opens, ['/v/Show/v1.mkv']);
    created.single.emitFrames();
    created.single.emitPosition(const Duration(seconds: 1));
    created.single.emitPosition(const Duration(seconds: 2));
    await tester.pump();
    await tester.pump();
    expect(
      tester
          .widget<AnimatedOpacity>(
            find.descendant(
              of: find.byType(FolderCard),
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .opacity,
      1,
    );

    await leave(tester, gesture);
    await tester.pump();
    controller.dispose();
    expect(created.single.disposeCount, 1);
  });

  // Issue #139: switching hovered cards must never present the previous
  // card's snippet on the new card. The real engine's frames signal is
  // video-params (track dimensions), which fires while the shared texture
  // still holds the previous file's last frame; a card may fade in only
  // once its own frames are actually presenting (frames signal followed
  // by a playback position from its own switch).

  testWidgets('A→B switch never presents A on B until B frames present', (
    tester,
  ) async {
    final (created, controller) = await pumpCards(tester, [
      ('/v/a.mkv', const Duration(seconds: 95)),
      ('/v/b.mkv', const Duration(seconds: 95)),
    ]);
    final gesture = await enter(tester);

    // Hover A plays, presented.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created.single.opens, ['/v/a.mkv']);
    await presentFrames(tester, created.single);
    expect(cardOpacityOf(tester, 'still-0'), 1);

    // Move to B and let its debounce settle: B's file opens, but nothing
    // of B has presented yet — B still shows its still, never A's frame.
    await gesture.moveTo(const Offset(450, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created.single.opens, ['/v/a.mkv', '/v/b.mkv']);
    expect(cardOpacityOf(tester, 'still-1'), 0);
    expect(find.byKey(const Key('still-1')), findsOneWidget);
    expect(find.byKey(const Key('still-0')), findsOneWidget);

    // The engine's frames signal for B arrives (video-params at track
    // load) while the texture still holds A's last frame and no B
    // position has presented: B must still stay hidden.
    created.single.emitFrames();
    await tester.pump();
    await tester.pump();
    expect(cardOpacityOf(tester, 'still-1'), 0);

    // B's first presented position: now the snippet may fade in.
    created.single.emitPosition(const Duration(seconds: 86));
    created.single.emitPosition(const Duration(seconds: 87));
    await tester.pump();
    await tester.pump();
    expect(cardOpacityOf(tester, 'still-1'), 1);

    await leave(tester, gesture);
    await tester.pump();
    controller.dispose();
    expect(created.single.disposeCount, 1);
  });

  testWidgets(
    'rapid A→B→C sweep superseding B’s in-flight open never shows B on C',
    (tester) async {
      final holdB = Completer<void>();
      final (created, controller) = await pumpCards(tester, [
        ('/v/a.mkv', const Duration(seconds: 95)),
        ('/v/b.mkv', const Duration(seconds: 95)),
        ('/v/c.mkv', const Duration(seconds: 95)),
      ], onCreate: (fake) => fake.openHoldsByPath['/v/b.mkv'] = holdB);
      final gesture = await enter(tester);

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await presentFrames(tester, created.single);
      expect(cardOpacityOf(tester, 'still-0'), 1);

      // Hover B: its open is issued but held in flight.
      await gesture.moveTo(const Offset(450, 100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(created.single.opens, ['/v/a.mkv', '/v/b.mkv']);

      // Sweep to C before B's load lands: C still shows its still.
      await gesture.moveTo(const Offset(750, 100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(cardOpacityOf(tester, 'still-2'), 0);
      expect(find.byKey(const Key('still-2')), findsOneWidget);

      // B's superseded open now completes late, and B's frames signal
      // arrives with it: C must not fade in on B's snippet.
      holdB.complete();
      await tester.pump();
      await tester.pump();
      await tester.pump();
      created.single.emitFrames();
      await tester.pump();
      await tester.pump();
      expect(cardOpacityOf(tester, 'still-2'), 0);

      // C's own presentation lands: C fades in, loaded path is C's.
      created.single.emitPosition(const Duration(seconds: 86));
      created.single.emitPosition(const Duration(seconds: 87));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(cardOpacityOf(tester, 'still-2'), 1);
      expect(created.single.opens, ['/v/a.mkv', '/v/b.mkv', '/v/c.mkv']);
      expect(created.single.seeks, isEmpty);

      // Hovering B again re-opens B (the engine holds C), never seeks
      // inside C under B's card.
      await gesture.moveTo(const Offset(450, 100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(created.single.opens, [
        '/v/a.mkv',
        '/v/b.mkv',
        '/v/c.mkv',
        '/v/b.mkv',
      ]);
      expect(created.single.seeks, isEmpty);
      expect(cardOpacityOf(tester, 'still-1'), 0);

      await leave(tester, gesture);
      await tester.pump();
      controller.dispose();
      expect(created.single.disposeCount, 1);
    },
  );

  testWidgets(
    'same-file switch through the seek path stays hidden until the seek lands',
    (tester) async {
      final (created, controller) = await pumpCards(tester, [
        ('/v/x.mkv', const Duration(seconds: 95)),
        ('/v/x.mkv', const Duration(seconds: 295)),
      ]);
      final gesture = await enter(tester);

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await presentFrames(tester, created.single);
      expect(cardOpacityOf(tester, 'still-0'), 1);
      final engine = created.single;
      expect(engine.opens, ['/v/x.mkv']);

      // The second card is the same file: hover switches by seeking
      // inside it. While the seek is in flight the texture still shows
      // the first snippet's position — the second card stays hidden.
      final pendingSeek = Completer<void>();
      engine.seekHold = pendingSeek;
      await gesture.moveTo(const Offset(450, 100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(engine.seeks, [const Duration(seconds: 285)]);
      expect(cardOpacityOf(tester, 'still-1'), 0);

      // The seek completes but no position at the new place has been
      // presented yet: still hidden, still showing.
      pendingSeek.complete();
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(cardOpacityOf(tester, 'still-1'), 0);
      expect(engine.opens, ['/v/x.mkv']);

      // The new position presents: the second card fades in.
      engine.emitPosition(const Duration(seconds: 286));
      engine.emitPosition(const Duration(seconds: 287));
      await tester.pump();
      await tester.pump();
      expect(cardOpacityOf(tester, 'still-1'), 1);

      await leave(tester, gesture);
      await tester.pump();
      controller.dispose();
      expect(engine.disposeCount, 1);
    },
  );

  testWidgets('switching while B is still loading keeps B on its still', (
    tester,
  ) async {
    final holdB = Completer<void>();
    final (created, controller) = await pumpCards(tester, [
      ('/v/a.mkv', const Duration(seconds: 95)),
      ('/v/b.mkv', const Duration(seconds: 95)),
    ], onCreate: (fake) => fake.openHoldsByPath['/v/b.mkv'] = holdB);
    final gesture = await enter(tester);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await presentFrames(tester, created.single);
    expect(cardOpacityOf(tester, 'still-0'), 1);

    // Hover B while its load is held in flight: B shows its still, A is
    // back to its still, and no snippet layer presents A's frames on B.
    await gesture.moveTo(const Offset(450, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created.single.opens, ['/v/a.mkv', '/v/b.mkv']);
    expect(cardOpacityOf(tester, 'still-1'), 0);
    expect(find.byKey(const Key('still-1')), findsOneWidget);
    expect(find.byKey(const Key('still-0')), findsOneWidget);

    // B's load lands and its frames signal fires ahead of presentation:
    // B still waits. Its first presented position fades it in.
    holdB.complete();
    await tester.pump();
    await tester.pump();
    await tester.pump();
    created.single.emitFrames();
    await tester.pump();
    await tester.pump();
    expect(cardOpacityOf(tester, 'still-1'), 0);
    created.single.emitPosition(const Duration(seconds: 86));
    created.single.emitPosition(const Duration(seconds: 87));
    await tester.pump();
    await tester.pump();
    expect(cardOpacityOf(tester, 'still-1'), 1);

    await leave(tester, gesture);
    await tester.pump();
    controller.dispose();
    expect(created.single.disposeCount, 1);
  });

  testWidgets('switching away and back re-gates A until A presents again', (
    tester,
  ) async {
    final (created, controller) = await pumpCards(tester, [
      ('/v/a.mkv', const Duration(seconds: 95)),
      ('/v/b.mkv', const Duration(seconds: 95)),
    ]);
    final gesture = await enter(tester);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await presentFrames(tester, created.single);
    expect(cardOpacityOf(tester, 'still-0'), 1);

    await gesture.moveTo(const Offset(450, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await presentFrames(tester, created.single);
    expect(cardOpacityOf(tester, 'still-1'), 1);

    // Back to A: a fresh open of A, gated until A presents again — B's
    // frames must not carry over onto A's card.
    await gesture.moveTo(const Offset(150, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created.single.opens, ['/v/a.mkv', '/v/b.mkv', '/v/a.mkv']);
    expect(cardOpacityOf(tester, 'still-0'), 0);
    created.single.emitFrames();
    await tester.pump();
    await tester.pump();
    expect(cardOpacityOf(tester, 'still-0'), 0);
    created.single.emitPosition(const Duration(seconds: 86));
    created.single.emitPosition(const Duration(seconds: 87));
    await tester.pump();
    await tester.pump();
    expect(cardOpacityOf(tester, 'still-0'), 1);

    await leave(tester, gesture);
    await tester.pump();
    controller.dispose();
    expect(created.single.disposeCount, 1);
  });

  testWidgets('grid card → folder chip switch never presents across', (
    tester,
  ) async {
    final created = <FakeHoverPlayback>[];
    final controller = HoverPreviewController(() {
      final fake = FakeHoverPlayback();
      created.add(fake);
      return fake;
    });
    tester.view
      ..physicalSize = const Size(1600, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Align(
          alignment: Alignment.topLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 300,
                child: VideoCard(
                  video: const LibraryVideo(
                    path: '/v/Show/v1.mkv',
                    file: 'v1.mkv',
                    title: 'v1',
                    duration: Duration(seconds: 600),
                    position: Duration(seconds: 95),
                  ),
                  index: 0,
                  onOpen: () {},
                  hoverController: controller,
                ),
              ),
              SizedBox(
                width: 900,
                child: FolderCard(
                  folder: VideoFolder(
                    path: '/v/Show',
                    names: const ['Show'],
                    videos: const [
                      LibraryVideo(
                        path: '/v/Show/v1.mkv',
                        file: 'v1.mkv',
                        title: 'v1',
                        duration: Duration(seconds: 600),
                      ),
                    ],
                  ),
                  index: 1,
                  filter: LibraryFilter.all,
                  onOpen: () {},
                  onPlay: (_) {},
                  hoverController: controller,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    double gridOpacity() => tester
        .widget<AnimatedOpacity>(
          find.descendant(
            of: find.byType(VideoCard),
            matching: find.byType(AnimatedOpacity),
          ),
        )
        .opacity;
    double chipOpacity() => tester
        .widget<AnimatedOpacity>(
          find.descendant(
            of: find.byType(FolderCard),
            matching: find.byType(AnimatedOpacity),
          ),
        )
        .opacity;

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.addPointer(location: const Offset(1500, 700));
    await tester.pump();
    await gesture.moveTo(
      tester.getCenter(
        find
            .descendant(
              of: find.byType(VideoCard),
              matching: find.byType(FrameStill),
            )
            .first,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(1));
    expect(created.single.opens, ['/v/Show/v1.mkv']);
    await presentFrames(tester, created.single);
    expect(gridOpacity(), 1);

    // The same file as a folder chip: hover switches by seeking inside
    // the loaded file. Until the seek presents, the chip must keep its
    // still at opacity 0 — the grid snippet's frames never show on it.
    await gesture.moveTo(
      tester.getCenter(
        find
            .descendant(
              of: find.byType(FolderCard),
              matching: find.byType(FrameStill),
            )
            .first,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created.single.opens, ['/v/Show/v1.mkv']);
    expect(created.single.seeks, [Duration.zero]);
    expect(chipOpacity(), 0);

    created.single.emitPosition(const Duration(seconds: 1));
    created.single.emitPosition(const Duration(seconds: 2));
    await tester.pump();
    await tester.pump();
    expect(chipOpacity(), 1);

    await gesture.moveTo(const Offset(1500, 700));
    await tester.pump();
    controller.dispose();
    expect(created.single.disposeCount, 1);
  });

  testWidgets('exiting while a switch queues behind a held open never opens', (
    tester,
  ) async {
    final holdA = Completer<void>();
    final (created, controller) = await pumpCards(tester, [
      ('/v/a.mkv', const Duration(seconds: 95)),
      ('/v/b.mkv', const Duration(seconds: 95)),
    ], onCreate: (fake) => fake.openHoldsByPath['/v/a.mkv'] = holdA);
    final gesture = await enter(tester);

    // Hover A: its open is issued and held. Hover B: its switch queues
    // behind A's. Leave B before A's load lands: B's queued switch is
    // retired and must never open when it reaches the front.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created.single.opens, ['/v/a.mkv']);
    await gesture.moveTo(const Offset(450, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await leave(tester, gesture);
    await tester.pump();

    holdA.complete();
    await tester.pump();
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(created.single.opens, ['/v/a.mkv']);
    expect(created.single.seeks, isEmpty);
    expect(created.single.isPlaying, isFalse);
    expect(created.single.playingCalls.last, isFalse);

    // The engine is unharmed: hovering A again seeks inside the loaded
    // file and presents normally.
    await gesture.moveTo(const Offset(150, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created.single.opens, ['/v/a.mkv']);
    expect(created.single.seeks, [const Duration(seconds: 85)]);
    await presentFrames(tester, created.single);
    expect(cardOpacityOf(tester, 'still-0'), 1);

    await leave(tester, gesture);
    await tester.pump();
    controller.dispose();
    expect(created.single.disposeCount, 1);
  });

  testWidgets('settled hover-exit cycles do not accumulate retired tokens', (
    tester,
  ) async {
    final (created, controller) = await pumpFrame(tester);
    final gesture = await enter(tester);

    // Each cycle settles its switch before the pointer leaves, so the
    // exit has nothing pending to suppress: no token is retired, and
    // the retired set does not grow with hover count. (Exiting while
    // a switch is queued still retires — see the queued-switch test.)
    for (var cycle = 0; cycle < 12; cycle++) {
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(created.single.opens, ['/v/film.mkv']);
      await presentFrames(tester, created.single);
      await leave(tester, gesture);
      await tester.pump();
      expect(controller.retiredTokenCount, 0);
      await gesture.moveTo(const Offset(150, 100));
      await tester.pump();
    }

    await leave(tester, gesture);
    await tester.pump();
    controller.dispose();
    expect(created.single.disposeCount, 1);
  });

  testWidgets('frames signal dropping clears same-path carry-over', (
    tester,
  ) async {
    final (created, controller) = await pumpCards(tester, [
      ('/v/x.mkv', const Duration(seconds: 95)),
      ('/v/x.mkv', const Duration(seconds: 295)),
    ]);
    final gesture = await enter(tester);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await presentFrames(tester, created.single);
    expect(cardOpacityOf(tester, 'still-0'), 1);
    final engine = created.single;

    // The frames signal drops (zeroed params): the presenting card
    // keeps showing meanwhile, but the earned frames half is gone.
    engine.emitNoFrames();
    await tester.pump();
    await tester.pump();
    expect(cardOpacityOf(tester, 'still-0'), 1);

    // The same-file seek switch must now earn a fresh frames signal:
    // a presented position alone no longer fades the second card in.
    await gesture.moveTo(const Offset(450, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(engine.opens, ['/v/x.mkv']);
    expect(engine.seeks, [const Duration(seconds: 285)]);
    expect(cardOpacityOf(tester, 'still-1'), 0);
    engine.emitPosition(const Duration(seconds: 286));
    engine.emitPosition(const Duration(seconds: 287));
    await tester.pump();
    await tester.pump();
    expect(cardOpacityOf(tester, 'still-1'), 0);

    // Fresh frames for this switch, position already landed: fade in.
    engine.emitFrames();
    await tester.pump();
    await tester.pump();
    expect(cardOpacityOf(tester, 'still-1'), 1);

    await leave(tester, gesture);
    await tester.pump();
    controller.dispose();
    expect(engine.disposeCount, 1);
  });

  // Issue #139 correction round 2 (operator runtime sweep, PR #141 head):
  // the real engine announces a switch's load/seek position (0, then the
  // start target) before the new file's first frame is presented into
  // the shared texture, which still holds the previous file's last
  // frame. A single post-open position therefore cannot earn the fade-
  // in — only playback advancing past the switch target does.

  testWidgets(
    'A→B switch: load and start-position announcements never fade B in',
    (tester) async {
      final (created, controller) = await pumpCards(tester, [
        ('/v/a.mkv', const Duration(seconds: 95)),
        ('/v/b.mkv', const Duration(seconds: 95)),
      ]);
      final gesture = await enter(tester);

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await presentFrames(tester, created.single);
      expect(cardOpacityOf(tester, 'still-0'), 1);

      // Move to B and settle: B opens (start 85s). The real engine's
      // frames signal (video-params) and its load/seek position
      // announcements arrive before B's first frame presents, while the
      // shared texture still holds A's last frame. None of them may
      // fade B in.
      await gesture.moveTo(const Offset(450, 100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(created.single.opens, ['/v/a.mkv', '/v/b.mkv']);
      created.single.emitFrames();
      await tester.pump();
      await tester.pump();
      expect(cardOpacityOf(tester, 'still-1'), 0);
      created.single.emitPosition(Duration.zero);
      await tester.pump();
      await tester.pump();
      expect(cardOpacityOf(tester, 'still-1'), 0);
      // The start-target announcement itself: still no B frame presented.
      created.single.emitPosition(const Duration(seconds: 85));
      await tester.pump();
      await tester.pump();
      expect(cardOpacityOf(tester, 'still-1'), 0);

      // Playback advancing past the target: B's frames are presenting,
      // so the snippet may fade in.
      created.single.emitPosition(const Duration(seconds: 86));
      created.single.emitPosition(const Duration(seconds: 87));
      await tester.pump();
      await tester.pump();
      expect(cardOpacityOf(tester, 'still-1'), 1);

      await leave(tester, gesture);
      await tester.pump();
      controller.dispose();
      expect(created.single.disposeCount, 1);
    },
  );

  testWidgets('same-file re-hover: stale pre-seek position never fades the '
      'restarted snippet in', (tester) async {
    final (created, controller) = await pumpFrame(tester);
    final gesture = await enter(tester);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await presentFrames(tester, created.single);
    AnimatedOpacity opacityNow() => tester.widget(find.byType(AnimatedOpacity));
    expect(opacityNow().opacity, 1);

    // The snippet plays on to 100s, then the pointer leaves.
    created.single.emitPosition(const Duration(seconds: 100));
    await tester.pump();
    await leave(tester, gesture);
    await tester.pump();

    // Re-hovering the same card seeks back to 85s. A stale pre-seek
    // position announcement (100s) must not fade the snippet in on
    // the pre-seek frame, and neither must the seek-target
    // announcement (85s) before playback advances past it.
    await gesture.moveTo(const Offset(150, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created.single.seeks, [const Duration(seconds: 85)]);
    created.single.emitPosition(const Duration(seconds: 100));
    await tester.pump();
    await tester.pump();
    expect(opacityNow().opacity, 0);
    created.single.emitPosition(const Duration(seconds: 85));
    await tester.pump();
    await tester.pump();
    expect(opacityNow().opacity, 0);
    created.single.emitPosition(const Duration(seconds: 86));
    created.single.emitPosition(const Duration(seconds: 87));
    await tester.pump();
    await tester.pump();
    expect(opacityNow().opacity, 1);

    await leave(tester, gesture);
    await tester.pump();
    controller.dispose();
    expect(created.single.disposeCount, 1);
  });

  testWidgets('an engine without a frames signal also waits for advance past '
      'the start', (tester) async {
    final created = <FakePlainHoverPlayback>[];
    final controller = HoverPreviewController(() {
      final fake = FakePlainHoverPlayback();
      created.add(fake);
      return fake;
    });
    await pumpFrame(tester, controller: controller);
    final gesture = await enter(tester);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created.single.opens, ['/v/film.mkv']);
    AnimatedOpacity opacityNow() => tester.widget(find.byType(AnimatedOpacity));

    // The start-target announcement alone is not a presented frame.
    created.single.emitPosition(const Duration(seconds: 85));
    await tester.pump();
    await tester.pump();
    expect(opacityNow().opacity, 0);
    created.single.emitPosition(const Duration(seconds: 86));
    created.single.emitPosition(const Duration(seconds: 87));
    await tester.pump();
    await tester.pump();
    expect(opacityNow().opacity, 1);

    await leave(tester, gesture);
    await tester.pump();
    controller.dispose();
    expect(created.single.disposed, isTrue);
  });
}

void _noop() {}

class _MockSidecar extends Mock implements SidecarClient {}

class _MockFolders extends Mock implements MediaFolderRepository {}

final _heroPauseWire = {
  'folders': [
    {'path': '/v/Show', 'name': 'Show', 'count': 2},
  ],
  'videos': [
    {
      'path': '/v/Show/S01E01.mkv',
      'file': 'S01E01.mkv',
      'title': 'S01E01',
      'episode': 1,
      'duration_ms': 2650000,
      'position_ms': 0,
      'status': 'new',
      'subtitles': ['EN'],
      'has_subtitles': true,
      'saved_words': 0,
    },
    {
      'path': '/v/Show/S01E02.mkv',
      'file': 'S01E02.mkv',
      'title': 'S01E02',
      'episode': 2,
      'duration_ms': 2650000,
      'position_ms': 1834000,
      'status': 'progress',
      'subtitles': ['EN'],
      'has_subtitles': true,
      'saved_words': 0,
    },
  ],
  'resume': {
    'path': '/v/Show/S01E02.mkv',
    'upcoming': {'minutes': 6, 'count': 0, 'words': <Object>[]},
  },
};
