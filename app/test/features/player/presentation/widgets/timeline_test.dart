import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/player/domain/entities/loop_range.dart';
import 'package:learnflex/features/player/domain/entities/marker.dart';
import 'package:learnflex/features/player/domain/entities/media_session.dart';
import 'package:learnflex/features/player/domain/entities/playback_snapshot.dart';
import 'package:learnflex/features/player/domain/entities/player_preferences.dart';
import 'package:learnflex/features/player/domain/repositories/media_repository.dart';
import 'package:learnflex/features/player/domain/repositories/player_preferences_repository.dart';
import 'package:learnflex/features/player/domain/usecases/replay_line.dart';
import 'package:learnflex/features/player/domain/usecases/save_position.dart';
import 'package:learnflex/features/player/domain/usecases/seek_by.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_cubit.dart';
import 'package:learnflex/features/player/presentation/widgets/timeline.dart';
import 'package:learnflex/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../support/fake_video_player.dart';

class FakeMedia extends Mock implements MediaRepository {}

class FakePreferences extends Mock implements PlayerPreferencesRepository {}

void main() {
  late FakeVideoPlayer player;
  late FakeMedia media;
  late FakePreferences preferences;
  late PlaybackCubit cubit;

  setUpAll(() {
    registerFallbackValue(Duration.zero);
    registerFallbackValue(false);
    registerFallbackValue('');
  });

  setUp(() {
    player = FakeVideoPlayer()
      ..snapshot = const PlaybackSnapshot(duration: Duration(seconds: 100))
      ..at = const Duration(seconds: 30);
    media = FakeMedia();
    preferences = FakePreferences();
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
    cubit = PlaybackCubit(
      player,
      media,
      preferences,
      SavePosition(media),
      SeekBy(player),
      ReplayLine(player),
      every: const Duration(hours: 1),
    );
  });

  tearDown(() async {
    if (!cubit.isClosed) unawaited(cubit.close());
    await player.close();
  });

  /// Opens the file and pumps the timeline with its seeks routed through the
  /// cubit, as the player wires it.
  Future<void> pumpTimeline(
    WidgetTester tester, {
    List<Marker> markers = const [],
  }) async {
    await tester.runAsync(
      () => cubit.open((path: '/films/one.mkv', resume: null, prewatch: false)),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              child: Timeline(
                player: player,
                loop: const LoopRange(),
                markers: markers,
                onSeek: cubit.seekTo,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  void savedSpot(Duration spot) =>
      verify(() => media.savePosition('m1', position: spot, finished: false))
          .called(1);

  testWidgets('a semantics step saves the spot it lands on', (tester) async {
    await pumpTimeline(tester);

    final seek = tester.widget<Semantics>(
      find.descendant(
        of: find.byType(Timeline),
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.onIncrease != null,
        ),
      ),
    );
    seek.properties.onIncrease!();
    await tester.pump();
    await tester.pump();

    expect(player.seeks, [const Duration(seconds: 35)]);
    savedSpot(const Duration(seconds: 35));
  });

  testWidgets('ending a drag saves the spot landed on', (tester) async {
    await pumpTimeline(tester);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(Timeline)),
    );
    await gesture.moveBy(const Offset(100, 0));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    await tester.pump();

    expect(player.seeks, [const Duration(seconds: 75)]);
    savedSpot(const Duration(seconds: 75));
  });

  testWidgets('tapping a marker saves the spot before its line', (
    tester,
  ) async {
    await pumpTimeline(
      tester,
      markers: const [
        (
          at: Duration(seconds: 50),
          term: 'hello',
          expression: false,
          saved: false,
        ),
      ],
    );

    final topLeft = tester.getTopLeft(find.byType(Timeline));
    final center = tester.getCenter(find.byType(Timeline));
    await tester.tapAt(Offset(topLeft.dx + 200, center.dy));
    await tester.pump();
    await tester.pump();

    expect(player.seeks, [const Duration(seconds: 48)]);
    savedSpot(const Duration(seconds: 48));
  });
}
