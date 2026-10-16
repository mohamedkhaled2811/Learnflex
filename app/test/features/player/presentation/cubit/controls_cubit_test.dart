import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/player/domain/entities/loop_range.dart';
import 'package:learnflex/features/player/presentation/cubit/controls_cubit.dart';

import '../../../../support/fake_video_player.dart';

void main() {
  late FakeVideoPlayer player;
  late ControlsCubit cubit;

  setUp(() {
    player = FakeVideoPlayer();
    cubit = ControlsCubit(player);
  });

  tearDown(() => cubit.close());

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
    await cubit.toggleFullscreen();
    cubit.over(true);
    cubit.wake();

    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(cubit.state.overBar, isTrue);
    expect(cubit.state.visible, isTrue);
  });

  test('in fullscreen the bar leaves once the pointer rests', () async {
    await cubit.close();
    cubit = ControlsCubit(player, hideAfter: const Duration(milliseconds: 20));
    await cubit.toggleFullscreen();
    cubit.wake();

    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(cubit.state.visible, isFalse);

    cubit.wake();
    expect(cubit.state.visible, isTrue);
  });

  test('outside fullscreen the bar never hides itself', () async {
    cubit.wake();

    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(cubit.state.visible, isTrue);
  });
}
