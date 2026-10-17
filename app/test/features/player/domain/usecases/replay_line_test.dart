import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/player/domain/entities/playback_snapshot.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';
import 'package:learnflex/features/player/domain/usecases/replay_line.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:mocktail/mocktail.dart';

class FakeVideoPlayer extends Mock implements VideoPlayerRepository {}

/// Line 0 is heard from 0 to 1 s, line 1 from 1 s to 2 s.
List<Cue> lines() => [
  for (var i = 0; i < 3; i++)
    Cue(
      i,
      Duration(milliseconds: i * 1000),
      Duration(milliseconds: i * 1000 + 1000),
      'line $i',
    ),
];

void main() {
  late FakeVideoPlayer player;
  late StreamController<Duration> ticks;
  late ReplayLine replay;
  late List<double> rates;
  late List<Duration> seeks;
  var snapshot = const PlaybackSnapshot();

  setUpAll(() => registerFallbackValue(Duration.zero));

  setUp(() {
    player = FakeVideoPlayer();
    ticks = StreamController<Duration>.broadcast();
    replay = ReplayLine(player);
    rates = [];
    seeks = [];
    snapshot = const PlaybackSnapshot();
    when(() => player.now).thenAnswer((_) => snapshot);
    when(() => player.position).thenAnswer((_) => ticks.stream);
    when(() => player.play()).thenAnswer((_) async {});
    when(() => player.seek(any())).thenAnswer((invocation) async {
      seeks.add(invocation.positionalArguments.first as Duration);
    });
    when(() => player.setRate(any())).thenAnswer((invocation) async {
      final rate = invocation.positionalArguments.first as double;
      rates.add(rate);
      snapshot = PlaybackSnapshot(rate: rate);
    });
  });

  tearDown(() => ticks.close());

  test('goes back to the start of the line being heard', () {
    final played = replay.call(
      cues: lines(),
      position: const Duration(milliseconds: 1500),
      offset: Duration.zero,
    );

    expect(played, isTrue);
    expect(seeks, [const Duration(seconds: 1)]);
  });

  test('the offset moves the line with the subtitles', () {
    replay.call(
      cues: lines(),
      position: const Duration(milliseconds: 1500),
      offset: const Duration(milliseconds: 500),
    );

    expect(seeks, [const Duration(milliseconds: 1500)]);
  });

  test('nothing heard yet is nothing to replay', () {
    final played = replay.call(
      cues: lines(),
      position: const Duration(milliseconds: 1500),
      offset: const Duration(seconds: 2),
    );

    expect(played, isFalse);
    expect(seeks, isEmpty);
    verifyNever(() => player.play());
  });

  test(
    'slow replays at three quarters and puts the rate back at the line end',
    () async {
      replay.call(
        cues: lines(),
        position: const Duration(milliseconds: 1500),
        offset: Duration.zero,
        slow: true,
      );
      expect(rates, [ReplayLine.slowRate]);

      ticks.add(const Duration(milliseconds: 2100)); // past line 1's end
      await pumpEventQueue();

      expect(rates, [ReplayLine.slowRate, 1.0]);
    },
  );

  test('slow pressed while already slow comes back to normal speed', () async {
    snapshot = const PlaybackSnapshot(rate: ReplayLine.slowRate);

    replay.call(
      cues: lines(),
      position: const Duration(milliseconds: 1500),
      offset: Duration.zero,
      slow: true,
    );
    ticks.add(const Duration(milliseconds: 2100));
    await pumpEventQueue();

    expect(rates, [ReplayLine.slowRate, 1.0]);
  });
}
