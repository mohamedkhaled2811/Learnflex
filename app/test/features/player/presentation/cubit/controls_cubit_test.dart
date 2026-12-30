import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/player/domain/entities/loop_range.dart';
import 'package:learnflex/features/player/presentation/cubit/controls_cubit.dart';

import '../../../../support/fake_video_player.dart';

/// An engine whose window refuses to change fullscreen.
class _RefusingWindow extends FakeVideoPlayer {
  @override
  Future<void> setFullscreen(bool fullscreen) async {
    await super.setFullscreen(fullscreen);
    throw StateError('the window refused');
  }
}

void main() {
  late FakeVideoPlayer player;
  late ControlsCubit cubit;

  setUp(() {
    player = FakeVideoPlayer();
    cubit = ControlsCubit(player);
  });

  tearDown(() => cubit.close());

  /// A cubit whose chrome hides after [ms] milliseconds without activity.
  ControlsCubit shortCubit({int ms = 20}) =>
      ControlsCubit(player, hideAfter: Duration(milliseconds: ms));

  Future<void> pastHide() =>
      Future<void>.delayed(const Duration(milliseconds: 80));

  test('fullscreen is the window’s, and the engine is told', () async {
    await cubit.toggleFullscreen();

    expect(cubit.state.fullscreen, isTrue);
    expect(player.fullscreen, [true]);

    await cubit.toggleFullscreen();

    expect(cubit.state.fullscreen, isFalse);
    expect(player.fullscreen, [true, false]);
  });

  test('Escape says whether it had a fullscreen to leave', () async {
    expect(await cubit.leaveFullscreen(), isFalse);

    await cubit.toggleFullscreen();

    expect(await cubit.leaveFullscreen(), isTrue);
    expect(cubit.state.fullscreen, isFalse);
  });

  test('a window that refuses fullscreen leaves the state as it was', () async {
    await cubit.close();
    final refusing = _RefusingWindow();
    cubit = ControlsCubit(refusing);

    await cubit.toggleFullscreen();

    expect(refusing.fullscreen, [true]);
    expect(cubit.state.fullscreen, isFalse);
    expect(await cubit.leaveFullscreen(), isFalse);
  });

  test('a refusal to leave fullscreen keeps the window’s fullscreen', () async {
    await cubit.close();
    final refusing = _RefusingWindow();
    cubit = ControlsCubit(refusing);
    cubit.syncWindowFullscreen(true);

    await cubit.toggleFullscreen();

    expect(cubit.state.fullscreen, isTrue);
  });

  test('the window’s own fullscreen is taken without asking the engine', () {
    cubit.syncWindowFullscreen(true);

    expect(cubit.state.fullscreen, isTrue);
    expect(player.fullscreen, isEmpty);

    cubit.syncWindowFullscreen(false);

    expect(cubit.state.fullscreen, isFalse);
    expect(player.fullscreen, isEmpty);
  });

  test('the window leaving fullscreen on its own is not a leave to ask', () async {
    await cubit.toggleFullscreen();
    cubit.syncWindowFullscreen(false);

    expect(cubit.state.fullscreen, isFalse);
    expect(await cubit.leaveFullscreen(), isFalse);
    expect(player.fullscreen, [true]);
  });

  test('the window changing fullscreen counts as activity', () async {
    await cubit.close();
    cubit = shortCubit();
    cubit.setPlaying(true);
    await pastHide();
    expect(cubit.state.idle, isTrue);

    cubit.syncWindowFullscreen(true);

    expect(cubit.state.idle, isFalse);

    // The wait restarted: the chrome goes again after a full wait.
    await pastHide();
    expect(cubit.state.idle, isTrue);
  });

  test('entering and leaving fullscreen shows the chrome again', () async {
    await cubit.close();
    cubit = shortCubit();
    cubit.setPlaying(true);
    await pastHide();
    expect(cubit.state.idle, isTrue);

    await cubit.toggleFullscreen();
    expect(cubit.state.fullscreen, isTrue);
    expect(cubit.state.idle, isFalse);

    await pastHide();
    expect(cubit.state.idle, isTrue);

    await cubit.leaveFullscreen();
    expect(cubit.state.fullscreen, isFalse);
    expect(cubit.state.idle, isFalse);
  });

  test('the A-B button walks A, then B, then clear', () {
    player.at = const Duration(seconds: 10);

    cubit.cycleLoop();
    expect(cubit.state.loop, const LoopRange(a: Duration(seconds: 10)));

    player.at = const Duration(seconds: 30);
    cubit.cycleLoop();
    expect(
      cubit.state.loop,
      const LoopRange(a: Duration(seconds: 10), b: Duration(seconds: 30)),
    );

    cubit.cycleLoop();
    expect(cubit.state.loop, LoopRange.none);
    expect(player.loops, [
      const LoopRange(a: Duration(seconds: 10)),
      const LoopRange(a: Duration(seconds: 10), b: Duration(seconds: 30)),
      LoopRange.none,
    ]);
  });

  test('the bar stays put while the pointer is over it', () async {
    await cubit.close();
    cubit = shortCubit();
    cubit.setPlaying(true);
    cubit.over(true);
    cubit.wake();

    await pastHide();

    expect(cubit.state.overBar, isTrue);
    expect(cubit.state.visible, isTrue);

    cubit.over(false);
    await pastHide();
    expect(cubit.state.visible, isFalse);
  });

  test('in fullscreen the bar leaves once the pointer rests', () async {
    await cubit.close();
    cubit = shortCubit();
    await cubit.toggleFullscreen();
    cubit.setPlaying(true);
    cubit.wake();

    await pastHide();

    expect(cubit.state.visible, isFalse);

    cubit.wake();
    expect(cubit.state.visible, isTrue);
  });

  test(
    'while playing the bar hides after inactivity, fullscreen or not',
    () async {
      await cubit.close();
      cubit = shortCubit();
      cubit.setPlaying(true);

      await pastHide();

      expect(cubit.state.playing, isTrue);
      expect(cubit.state.visible, isFalse);
    },
  );

  test('while paused the bar never hides itself', () async {
    await cubit.close();
    cubit = shortCubit();
    cubit.wake();
    cubit.onKeyPressed();

    await pastHide();

    expect(cubit.state.playing, isFalse);
    expect(cubit.state.visible, isTrue);
  });

  test('mouse or key activity while hidden shows the bar again', () async {
    final activities = <(String, void Function(ControlsCubit))>[
      ('mouse', (c) => c.wake()),
      ('key', (c) => c.onKeyPressed()),
    ];
    for (final (name, activity) in activities) {
      await cubit.close();
      cubit = shortCubit();
      cubit.setPlaying(true);
      await pastHide();
      expect(cubit.state.visible, isFalse, reason: name);

      activity(cubit);
      expect(cubit.state.visible, isTrue, reason: name);

      // The timer restarted: the bar goes again after a full wait.
      await pastHide();
      expect(cubit.state.visible, isFalse, reason: name);
    }
  });

  test('activity while playing restarts the hide timer', () async {
    await cubit.close();
    cubit = shortCubit(ms: 50);
    cubit.setPlaying(true);
    cubit.wake();

    await Future<void>.delayed(const Duration(milliseconds: 25));
    cubit.onKeyPressed();
    await Future<void>.delayed(const Duration(milliseconds: 25));

    // Past the first wait, short of the restarted one.
    expect(cubit.state.visible, isTrue);

    await pastHide();
    expect(cubit.state.visible, isFalse);
  });

  test('pausing while hidden shows the bar and keeps it', () async {
    await cubit.close();
    cubit = shortCubit();
    cubit.setPlaying(true);
    await pastHide();
    expect(cubit.state.visible, isFalse);

    cubit.setPlaying(false);
    expect(cubit.state.playing, isFalse);
    expect(cubit.state.visible, isTrue);

    await pastHide();
    expect(cubit.state.visible, isTrue);
  });

  test('resuming play starts the hide timer again', () async {
    await cubit.close();
    cubit = shortCubit();
    cubit.setPlaying(false);

    cubit.setPlaying(true);
    expect(cubit.state.visible, isTrue);

    await pastHide();
    expect(cubit.state.visible, isFalse);
  });

  test('the engine reporting pause and play drives the bar', () async {
    await cubit.close();
    cubit = shortCubit();

    player.report(playing: true);
    await pumpEventQueue();
    expect(cubit.state.playing, isTrue);

    await pastHide();
    expect(cubit.state.visible, isFalse);

    player.report(playing: false);
    await pumpEventQueue();
    expect(cubit.state.playing, isFalse);
    expect(cubit.state.visible, isTrue);

    await pastHide();
    expect(cubit.state.visible, isTrue);
  });

  test('the engine reporting playing again is not activity', () async {
    await cubit.close();
    cubit = shortCubit(ms: 50);
    cubit.setPlaying(true);
    cubit.wake();

    await Future<void>.delayed(const Duration(milliseconds: 25));
    player.report(playing: true);
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 40));

    // The second report did not restart the wait.
    expect(cubit.state.visible, isFalse);
  });

  test('close cancels the hide timer and drops later intents', () async {
    await cubit.close();
    cubit = shortCubit();
    final seen = <bool>[];
    final seenSub = cubit.stream.listen((state) => seen.add(state.visible));
    cubit.setPlaying(true);
    cubit.wake();

    await cubit.close();
    await pastHide();

    expect(cubit.isClosed, isTrue);
    expect(seen, isNot(contains(false)));

    cubit.wake();
    cubit.onKeyPressed();
    cubit.setPlaying(false);
    cubit.over(true);
    expect(cubit.state.visible, isTrue);
    await seenSub.cancel();
  });
}
