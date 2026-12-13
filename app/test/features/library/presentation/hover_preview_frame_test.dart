import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/presentation/widgets/hero_video_preview.dart';
import 'package:learnflex/features/library/presentation/widgets/hover_preview_frame.dart';
import 'package:learnflex/features/library/presentation/widgets/video_card.dart';
import 'package:learnflex/l10n/app_localizations.dart';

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

  /// How many times [dispose] was called; the real engine throws on a
  /// second dispose, so this fake does too.
  int disposeCount = 0;

  /// When set, [open] records its call then waits for this completer, so a
  /// test can finish the open late, after the hover has moved on.
  Completer<void>? openHold;

  /// When set, [seek] waits for this completer before completing.
  Completer<void>? seekHold;

  /// When true, [seek] throws once its hold releases.
  bool seekThrows = false;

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
    openedPath = path;
    openedStart = startAt;
    openedEnd = endAt;
    openedPlaying = playing;
    final hold = openHold;
    if (hold != null) await hold.future;
  }

  @override
  Future<void> setPlaying(bool playing) async {}

  @override
  Future<void> seek(Duration to) async {
    final hold = seekHold;
    if (hold != null) await hold.future;
    if (seekThrows) throw StateError('seek failed');
  }

  @override
  Widget video(BuildContext context) =>
      const SizedBox.expand(key: Key('fake-hover-video'));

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

  void emitFrames() => _frames.add(true);

  void emitError() => _failures.add(StateError('cannot play'));
}

void main() {
  Future<List<FakeHoverPlayback>> pumpFrame(
    WidgetTester tester, {
    String path = '/v/film.mkv',
    List<FakeHoverPlayback>? created,
    void Function(FakeHoverPlayback)? onCreate,
  }) async {
    final fakes = created ?? <FakeHoverPlayback>[];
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
              position: const Duration(seconds: 95),
              duration: const Duration(seconds: 600),
              createPlayback: () {
                final fake = FakeHoverPlayback();
                onCreate?.call(fake);
                fakes.add(fake);
                return fake;
              },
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
    return fakes;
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

  Future<void> leave(WidgetTester tester, TestGesture gesture) async {
    await gesture.moveTo(const Offset(1000, 700));
    await tester.pump();
  }

  testWidgets('no player before the debounce, then a snippet like the hero’s', (
    tester,
  ) async {
    final created = await pumpFrame(tester);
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
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);
    expect(find.byKey(const Key('still')), findsOneWidget);

    // Position alone does not fade the snippet in: frames must arrive.
    fake.emitPosition(const Duration(seconds: 86));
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
    expect(fake.disposed, isTrue);
    expect(find.byKey(const Key('fake-hover-video')), findsNothing);
    expect(find.byKey(const Key('still')), findsOneWidget);
  });

  testWidgets('leaving before the debounce creates no player', (tester) async {
    final created = await pumpFrame(tester);
    final gesture = await enter(tester);

    await tester.pump(const Duration(milliseconds: 100));
    await leave(tester, gesture);
    await tester.pump(const Duration(milliseconds: 500));

    expect(created, isEmpty);
    expect(find.byKey(const Key('still')), findsOneWidget);
  });

  testWidgets('a rapid sweep releases the previous engine', (tester) async {
    final created = await pumpFrame(tester);
    final gesture = await enter(tester);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(1));
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

    await leave(tester, gesture);
    await tester.pump();
    expect(created.single.disposed, isTrue);
    expect(find.byKey(const Key('fake-hover-video')), findsNothing);

    await gesture.moveTo(const Offset(150, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(2));
    expect(created.last.disposed, isFalse);
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

    await leave(tester, gesture);
    await tester.pump();
    expect(created.last.disposed, isTrue);
    expect(find.byKey(const Key('still')), findsOneWidget);
  });

  testWidgets('a snippet that cannot play falls back to the still', (
    tester,
  ) async {
    final created = await pumpFrame(tester);
    final gesture = await enter(tester);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

    created.single.emitError();
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('fake-hover-video')), findsNothing);
    expect(find.byKey(const Key('still')), findsOneWidget);
    await leave(tester, gesture);
    await tester.pump();
  });

  testWidgets('a hovered grid card plays with no play disc and no dim', (
    tester,
  ) async {
    final created = <FakeHoverPlayback>[];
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
              createPreviewPlayback: () {
                final fake = FakeHoverPlayback();
                created.add(fake);
                return fake;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // The duration sits inside the frame, bottom-right, not under the
    // title below it.
    final duration = find.text('10:00');
    expect(duration, findsOneWidget);
    expect(
      find.ancestor(of: duration, matching: find.byType(CardTitle)),
      findsNothing,
    );
    expect(
      find.ancestor(of: duration, matching: find.byType(DurationBadge)),
      findsOneWidget,
    );
    final frame = tester.getRect(find.byType(FrameStill).first);
    final badge = tester.getRect(duration);
    expect(badge.bottom, lessThanOrEqualTo(frame.bottom));
    expect(badge.right, lessThanOrEqualTo(frame.right));
    expect(tester.getCenter(duration).dx, greaterThan(frame.center.dx));
    expect(tester.getCenter(duration).dy, greaterThan(frame.center.dy));
    expect(
      find.descendant(
        of: find.byType(VideoCard),
        matching: find.byIcon(AppIcons.play),
      ),
      findsNothing,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is MouseRegion && w.cursor == SystemMouseCursors.click,
      ),
      findsWidgets,
    );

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
    // The duration badge sits above the playing snippet, in the frame.
    expect(find.text('10:00'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(VideoCard),
        matching: find.byIcon(AppIcons.play),
      ),
      findsNothing,
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is ColoredBox && w.color == const Color.fromRGBO(7, 7, 11, .28),
      ),
      findsNothing,
    );

    await gesture.moveTo(const Offset(1000, 700));
    await tester.pump();
    expect(created.single.disposeCount, 1);
    expect(find.byType(FrameStill), findsOneWidget);
  });

  testWidgets('a stale open finishing late does not dispose its successor', (
    tester,
  ) async {
    final pendingOpen = Completer<void>();
    var first = true;
    final created = await pumpFrame(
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

    // Leave while the first open is still pending, then hover again: a
    // successor engine is created and starts playing. The pending engine
    // is not disposed yet — its completion will dispose it, once.
    await leave(tester, gesture);
    await tester.pump();
    expect(created[0].disposeCount, 0);
    await gesture.moveTo(const Offset(150, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(2));
    created[1].emitPosition(const Duration(seconds: 86));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

    // The stale open finally completes: it must dispose only itself,
    // exactly once — a second dispose would throw, as the real engine's
    // does.
    pendingOpen.complete();
    await tester.pump();
    await tester.pump();
    expect(created[0].disposeCount, 1);
    expect(created[1].disposeCount, 0);
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await leave(tester, gesture);
    await tester.pump();
    expect(created[1].disposeCount, 1);
  });

  testWidgets('exiting during a pending open disposes it once, on completion', (
    tester,
  ) async {
    final pendingOpen = Completer<void>();
    final created = await pumpFrame(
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
    expect(created.single.disposeCount, 1);
    expect(find.byKey(const Key('still')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a path change under the pointer restarts for the new file', (
    tester,
  ) async {
    final created = await pumpFrame(tester, path: '/v/a.mkv');
    final gesture = await enter(tester);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(1));
    expect(created.single.openedPath, '/v/a.mkv');
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

    // The same slot rebuilds with another file; the pointer never moved.
    await pumpFrame(tester, path: '/v/b.mkv', created: created);
    await tester.pump();
    expect(created.single.disposed, isTrue);
    expect(find.byKey(const Key('fake-hover-video')), findsNothing);

    await tester.pump(const Duration(milliseconds: 300));
    expect(created, hasLength(1));

    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump();
    expect(created, hasLength(2));
    expect(created[1].openedPath, '/v/b.mkv');
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

    await leave(tester, gesture);
    await tester.pump();
    expect(created[1].disposed, isTrue);
  });

  testWidgets('a stream error while opening fails once and stays failed; a '
      'stale engine’s late seek error spares its successor', (tester) async {
    final pendingOpen = Completer<void>();
    var first = true;
    final created = await pumpFrame(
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
    final failed = created.single;

    // The engine errors on its stream while its open is still pending:
    // the still stays, nothing shows, and disposal waits for completion.
    failed.emitError();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('still')), findsOneWidget);
    expect(find.byKey(const Key('fake-hover-video')), findsNothing);
    expect(failed.disposeCount, 0);

    // The open then succeeds: the failed engine is disposed exactly
    // once and the snippet does not resurrect.
    pendingOpen.complete();
    await tester.pump();
    await tester.pump();
    expect(failed.disposeCount, 1);
    expect(find.byKey(const Key('still')), findsOneWidget);
    expect(find.byKey(const Key('fake-hover-video')), findsNothing);
    expect(tester.takeException(), isNull);

    // Hover again for a successor; make its loop seek hang, then fail it
    // late, after a third engine has taken its place.
    await leave(tester, gesture);
    await tester.pump();
    await gesture.moveTo(const Offset(150, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(2));
    final stale = created[1];
    final pendingSeek = Completer<void>();
    stale.seekHold = pendingSeek;
    stale.seekThrows = true;
    stale.emitPosition(const Duration(seconds: 116));
    await tester.pump();
    await tester.pump();

    await leave(tester, gesture);
    await tester.pump();
    expect(stale.disposeCount, 1);
    await gesture.moveTo(const Offset(150, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(3));
    final successor = created[2];
    successor.emitPosition(const Duration(seconds: 86));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);

    // The superseded engine's seek now fails late: it must not release
    // or fail the successor's snippet.
    pendingSeek.complete();
    await tester.pump();
    await tester.pump();
    expect(successor.disposeCount, 0);
    expect(find.byKey(const Key('fake-hover-video')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await leave(tester, gesture);
    await tester.pump();
    expect(successor.disposeCount, 1);
  });

  testWidgets('frames gate the snippet and a stall falls back to the still', (
    tester,
  ) async {
    final created = await pumpFrame(tester);
    final gesture = await enter(tester);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(1));
    AnimatedOpacity opacityNow() => tester.widget(find.byType(AnimatedOpacity));

    // (a) Position arrives but no frames: the layer stays hidden and the
    // still shows — never black.
    created[0].emitPosition(const Duration(seconds: 86));
    await tester.pump();
    await tester.pump();
    expect(opacityNow().opacity, 0);
    expect(find.byKey(const Key('still')), findsOneWidget);

    // (b) Frames arrive: the snippet fades in.
    created[0].emitFrames();
    await tester.pump();
    await tester.pump();
    expect(opacityNow().opacity, 1);
    expect(created[0].disposeCount, 0);

    await leave(tester, gesture);
    await tester.pump();
    expect(created[0].disposeCount, 1);

    // (c) A successor that advances position but never sends frames
    // stalls out: failed, still shown, engine disposed exactly once.
    await gesture.moveTo(const Offset(150, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(created, hasLength(2));
    created[1].emitPosition(const Duration(seconds: 86));
    await tester.pump();
    await tester.pump();
    expect(opacityNow().opacity, 0);

    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pump();
    expect(find.byKey(const Key('fake-hover-video')), findsNothing);
    expect(find.byKey(const Key('still')), findsOneWidget);
    expect(created[1].disposeCount, 1);
    expect(tester.takeException(), isNull);

    await leave(tester, gesture);
    await tester.pump();
    expect(created[1].disposeCount, 1);
  });
}
