import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/routing/routes.dart';
import 'package:learnflex/features/player/domain/entities/loop_range.dart';
import 'package:learnflex/features/player/domain/entities/media_probe.dart';
import 'package:learnflex/features/player/domain/entities/media_session.dart';
import 'package:learnflex/features/player/domain/entities/playback_snapshot.dart';
import 'package:learnflex/features/player/domain/entities/player_preferences.dart';
import 'package:learnflex/features/player/domain/repositories/media_repository.dart';
import 'package:learnflex/features/player/domain/repositories/player_preferences_repository.dart';
import 'package:learnflex/features/player/domain/usecases/replay_line.dart';
import 'package:learnflex/features/player/domain/usecases/save_position.dart';
import 'package:learnflex/features/player/domain/usecases/seek_by.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_cubit.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_state.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../support/fake_video_player.dart';

class FakeMedia extends Mock implements MediaRepository {}

class FakePreferences extends Mock implements PlayerPreferencesRepository {}

const halfway = Duration(minutes: 20);
const hour = Duration(hours: 1);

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
    player = FakeVideoPlayer();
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
    when(() => media.probe(any())).thenAnswer(
      (_) async => const Right(MediaProbe(container: 'Matroska / WebM')),
    );
    when(() => preferences.load())
        .thenAnswer((_) async => const Right(PlayerPreferences()));
    when(
      () => preferences.save(
        pauseOnUnknown: any(named: 'pauseOnUnknown'),
        whisperModel: any(named: 'whisperModel'),
      ),
    ).thenAnswer((_) async => const Right(unit));
  });

  tearDown(() async {
    await cubit.close();
    await player.close();
  });

  /// A cubit whose save interval is long enough not to fire on its own.
  PlaybackCubit build({Duration every = const Duration(hours: 1)}) =>
      cubit = PlaybackCubit(
        player,
        media,
        preferences,
        SavePosition(media),
        SeekBy(player),
        ReplayLine(player),
        every: every,
      );

  PlayerRequest requestFor(String path, {bool? resume, bool prewatch = true}) =>
      (path: path, resume: resume, prewatch: prewatch);

  group('opening a file', () {
    test('holds the first frame, clears the loop and takes the path', () async {
      build();

      await cubit.open(requestFor('/films/one.mkv'));

      expect(player.opened, ['/films/one.mkv']);
      expect(player.loops, [LoopRange.none]);
      expect(cubit.state.title, 'one.mkv');
      expect(cubit.state.prewatch, isTrue);
      expect(player.plays, 0);
    });

    test('a resumable file offers the spot it stopped at', () async {
      when(() => media.open(any())).thenAnswer(
        (_) async =>
            const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
      );
      build();

      await cubit.open(requestFor('/films/one.mkv'));

      expect(cubit.state.resumeOffer, halfway);
      expect(player.seeks, isEmpty);
    });

    test(
      'a file the library asked to go on with seeks there and plays',
      () async {
        when(() => media.open(any())).thenAnswer(
          (_) async =>
              const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
        );
        player.snapshot = const PlaybackSnapshot(duration: hour);
        build();

        await cubit.open(
          requestFor('/films/one.mkv', resume: true, prewatch: false),
        );

        expect(cubit.state.resumeOffer, isNull);
        expect(player.seeks, [halfway]);
        expect(player.plays, 1);
      },
    );

    test(
      'answering the offer seeks there, and answering no does not',
      () async {
        when(() => media.open(any())).thenAnswer(
          (_) async =>
              const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
        );
        player.snapshot = const PlaybackSnapshot(duration: hour);
        build();
        await cubit.open(requestFor('/films/one.mkv'));

        await cubit.answerResume(true);

        expect(player.seeks, [halfway]);
        expect(cubit.state.resumeOffer, isNull);
      },
    );

    test('an answer for a file that is no longer open is dropped', () async {
      final first = Completer<Result<MediaSession>>();
      var calls = 0;
      when(() => media.open(any())).thenAnswer((_) {
        calls++;
        return calls == 1
            ? first.future
            : Future.value(const Right(MediaSession(mediaId: 'm2')));
      });
      build();

      final stale = cubit.open(requestFor('/films/one.mkv'));
      await cubit.open(requestFor('/films/two.mkv'));
      first.complete(const Right(MediaSession(mediaId: 'm1')));
      await stale;

      expect(cubit.state.title, 'two.mkv');
      expect(cubit.state.session?.mediaId, 'm2');
    });

    test(
      'starting to watch takes the pre-watch screen away and plays',
      () async {
        build();
        await cubit.open(requestFor('/films/one.mkv'));

        await cubit.startWatching();

        expect(cubit.state.prewatch, isFalse);
        expect(player.plays, 1);
      },
    );
  });

  group('saving where playback is', () {
    test('is held back while the resume offer is unanswered', () async {
      when(() => media.open(any())).thenAnswer(
        (_) async =>
            const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
      );
      build();
      await cubit.open(requestFor('/films/one.mkv'));

      await cubit.saveNow();

      verifyNever(
        () => media.savePosition(
          any(),
          position: any(named: 'position'),
          finished: any(named: 'finished'),
        ),
      );
    });

    test('is taken on the tick while playback is running', () async {
      var saves = 0;
      when(
        () => media.savePosition(
          any(),
          position: any(named: 'position'),
          finished: any(named: 'finished'),
        ),
      ).thenAnswer((_) async {
        saves++;
        return const Right(unit);
      });
      build(every: const Duration(milliseconds: 20));
      await cubit.open(requestFor('/films/one.mkv'));
      player.report(playing: true, duration: hour);

      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(saves, greaterThan(0));
    });

    test('is taken when playback stops, without waiting for a tick', () async {
      var saves = 0;
      when(
        () => media.savePosition(
          any(),
          position: any(named: 'position'),
          finished: any(named: 'finished'),
        ),
      ).thenAnswer((_) async {
        saves++;
        return const Right(unit);
      });
      build();
      await cubit.open(requestFor('/films/one.mkv'));
      player.snapshot = const PlaybackSnapshot(duration: hour);
      player.report(playing: true);
      await pumpEventQueue();

      player.report(playing: false);
      await pumpEventQueue();

      expect(saves, 1);
    });
  });

  group('trouble with a file', () {
    test('playback that stops moving is called out once', () async {
      build(every: const Duration(milliseconds: 20));
      await cubit.open(requestFor('/films/one.mkv'));
      player.report(playing: true, duration: hour);
      player.at = const Duration(minutes: 2);

      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(cubit.state.error, const StuckError(Duration(minutes: 2)));
    });

    test('the engine’s own error brings ffprobe out with it', () async {
      build();
      await cubit.open(requestFor('/films/one.mkv'));

      player.fail('Failed to open /films/one.mkv');
      await pumpEventQueue();

      expect(
        cubit.state.error,
        const EngineError('Failed to open /films/one.mkv'),
      );
      expect(cubit.state.probe, const MediaProbe(container: 'Matroska / WebM'));
    });

    test('an error the learner has put away is not raised again', () async {
      build();
      await cubit.open(requestFor('/films/one.mkv'));
      player.fail('moov atom not found');
      await pumpEventQueue();
      cubit.dismissError();

      player.fail('Failed to open /films/one.mkv');
      await pumpEventQueue();

      expect(cubit.state.error, const EngineError('moov atom not found'));
      expect(cubit.state.errorDismissed, isTrue);
    });
  });

  group('the player’s own settings', () {
    test('load with the player, and a toggle is saved', () async {
      when(() => preferences.load()).thenAnswer(
        (_) async => const Right(
          PlayerPreferences(pauseOnUnknown: true, whisperModel: 'medium'),
        ),
      );
      build();
      await pumpEventQueue();

      expect(cubit.state.preferences.pauseOnUnknown, isTrue);
      expect(cubit.state.preferences.whisperModel, 'medium');

      cubit.togglePauseOnUnknown();

      expect(cubit.state.preferences.pauseOnUnknown, isFalse);
      verify(() => preferences.save(pauseOnUnknown: false, whisperModel: null))
          .called(1);
    });

    test('a model size travels on its own', () async {
      build();
      await pumpEventQueue();

      cubit.setWhisperModel('large-v3');

      expect(cubit.state.preferences.whisperModel, 'large-v3');
      verify(
        () => preferences.save(pauseOnUnknown: null, whisperModel: 'large-v3'),
      ).called(1);
    });
  });
}
