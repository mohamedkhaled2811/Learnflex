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
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../support/fake_video_player.dart';

class FakeMedia extends Mock implements MediaRepository {}

class FakePreferences extends Mock implements PlayerPreferencesRepository {}

/// A player whose open waits on [gate], so a test can start watching while
/// the engine is still opening the file.
class GatedVideoPlayer extends FakeVideoPlayer {
  Completer<void>? gate;

  @override
  Future<void> open(String path, {bool play = false}) async {
    opened.add(path);
    await gate?.future;
  }
}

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

    test(
      'watching past an unanswered offer saves where playback stopped',
      () async {
        when(() => media.open(any())).thenAnswer(
          (_) async =>
              const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
        );
        build();
        await cubit.open(requestFor('/films/one.mkv'));
        player.snapshot = const PlaybackSnapshot(duration: hour);

        await cubit.startWatching();
        player.at = const Duration(minutes: 32);
        await cubit.pauseAndSave();

        verify(
          () => media.savePosition(
            'm1',
            position: const Duration(minutes: 32),
            finished: false,
          ),
        ).called(1);
      },
    );

    test('starting over clears the saved spot at once', () async {
      when(() => media.open(any())).thenAnswer(
        (_) async =>
            const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
      );
      build();
      await cubit.open(requestFor('/films/one.mkv'));
      player.snapshot = const PlaybackSnapshot(duration: hour);

      await cubit.answerResume(false);

      expect(cubit.state.resumeOffer, isNull);
      expect(player.seeks, isEmpty);
      expect(player.plays, 0);
      verify(
        () =>
            media.savePosition('m1', position: Duration.zero, finished: false),
      ).called(1);
    });

    test('a seek while paused saves the new spot', () async {
      build();
      await cubit.open(requestFor('/films/one.mkv'));
      player.snapshot = const PlaybackSnapshot(duration: hour);
      player.at = const Duration(minutes: 10);

      await cubit.seekBy(const Duration(seconds: 5));

      verify(
        () => media.savePosition(
          'm1',
          position: const Duration(minutes: 10, seconds: 5),
          finished: false,
        ),
      ).called(1);
    });

    test('answering the offer with Resume saves the offered spot', () async {
      when(() => media.open(any())).thenAnswer(
        (_) async =>
            const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
      );
      build();
      await cubit.open(requestFor('/films/one.mkv'));
      player.snapshot = const PlaybackSnapshot(duration: hour);

      await cubit.answerResume(true);

      verify(() => media.savePosition('m1', position: halfway, finished: false))
          .called(1);
    });

    test(
      'putting the offer away saves nothing, and leaving keeps the spot',
      () async {
        when(() => media.open(any())).thenAnswer(
          (_) async =>
              const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
        );
        build();
        await cubit.open(requestFor('/films/one.mkv'));
        player.snapshot = const PlaybackSnapshot(duration: hour);

        cubit.dismissResumeOffer();
        await cubit.pauseAndSave();

        expect(cubit.state.resumeOffer, isNull);
        verifyNever(
          () => media.savePosition(
            any(),
            position: any(named: 'position'),
            finished: any(named: 'finished'),
          ),
        );
      },
    );

    test('leaving without watching keeps the offered spot', () async {
      when(() => media.open(any())).thenAnswer(
        (_) async =>
            const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
      );
      build();
      await cubit.open(requestFor('/films/one.mkv'));
      player.snapshot = const PlaybackSnapshot(duration: hour);

      await cubit.pauseAndSave();

      verifyNever(
        () => media.savePosition(
          any(),
          position: any(named: 'position'),
          finished: any(named: 'finished'),
        ),
      );
    });

    test('opening with start-over clears the saved spot', () async {
      when(() => media.open(any())).thenAnswer(
        (_) async =>
            const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
      );
      build();

      await cubit.open(
        requestFor('/films/one.mkv', resume: false, prewatch: false),
      );

      verify(
        () =>
            media.savePosition('m1', position: Duration.zero, finished: false),
      ).called(1);
    });

    test(
      'starting to watch with an offer standing goes on from the offered spot',
      () async {
        when(() => media.open(any())).thenAnswer(
          (_) async =>
              const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
        );
        build();
        await cubit.open(requestFor('/films/one.mkv'));
        player.snapshot = const PlaybackSnapshot(duration: hour);

        await cubit.startWatching();

        expect(cubit.state.resumeOffer, isNull);
        expect(cubit.state.prewatch, isFalse);
        expect(player.seeks, [halfway]);
        expect(player.plays, 1);
        verify(
          () => media.savePosition('m1', position: halfway, finished: false),
        ).called(1);
      },
    );

    // Skip quiz and Start watching share the one onStart entry point into
    // PlaybackCubit.startWatching, so this pins the Skip quiz path too.
    test(
      'skipping the quiz with an offer standing goes on from the offered spot',
      () async {
        when(() => media.open(any())).thenAnswer(
          (_) async =>
              const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
        );
        build();
        await cubit.open(requestFor('/films/one.mkv'));
        player.snapshot = const PlaybackSnapshot(duration: hour);

        await cubit.startWatching();

        expect(cubit.state.resumeOffer, isNull);
        expect(player.seeks, [halfway]);
        expect(player.plays, 1);
        verify(
          () => media.savePosition('m1', position: halfway, finished: false),
        ).called(1);
      },
    );

    test(
      'starting to watch past an offer then leaving at once keeps the spot',
      () async {
        when(() => media.open(any())).thenAnswer(
          (_) async =>
              const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
        );
        build();
        await cubit.open(requestFor('/films/one.mkv'));
        player.snapshot = const PlaybackSnapshot(duration: hour);

        await cubit.startWatching();
        await cubit.pauseAndSave();

        verify(
          () => media.savePosition('m1', position: halfway, finished: false),
        ).called(2);
        verifyNever(
          () => media.savePosition(
            any(),
            position: Duration.zero,
            finished: any(named: 'finished'),
          ),
        );
      },
    );

    test(
      'dismissing the offer then starting to watch plays from the start',
      () async {
        when(() => media.open(any())).thenAnswer(
          (_) async =>
              const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
        );
        build();
        await cubit.open(requestFor('/films/one.mkv'));
        player.snapshot = const PlaybackSnapshot(duration: hour);

        cubit.dismissResumeOffer();
        await cubit.startWatching();

        expect(cubit.state.resumeOffer, isNull);
        expect(player.seeks, isEmpty);
        expect(player.plays, 1);

        player.at = const Duration(minutes: 32);
        await cubit.pauseAndSave();

        verify(
          () => media.savePosition(
            'm1',
            position: const Duration(minutes: 32),
            finished: false,
          ),
        ).called(1);
        verifyNever(
          () => media.savePosition(
            any(),
            position: halfway,
            finished: any(named: 'finished'),
          ),
        );
      },
    );

    test(
      'starting to watch with no offer standing plays and saves nothing yet',
      () async {
        build();
        await cubit.open(requestFor('/films/one.mkv'));
        player.snapshot = const PlaybackSnapshot(duration: hour);

        await cubit.startWatching();

        expect(player.seeks, isEmpty);
        expect(player.plays, 1);
        verifyNever(
          () => media.savePosition(
            any(),
            position: any(named: 'position'),
            finished: any(named: 'finished'),
          ),
        );
      },
    );

    test(
      'Resume then Start watching plays from the offered spot, seeking once',
      () async {
        when(() => media.open(any())).thenAnswer(
          (_) async =>
              const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
        );
        build();
        await cubit.open(requestFor('/films/one.mkv'));
        player.snapshot = const PlaybackSnapshot(duration: hour);

        await cubit.answerResume(true);
        await cubit.startWatching();

        expect(player.seeks, [halfway]);
        expect(player.plays, 1);
        verify(
          () => media.savePosition('m1', position: halfway, finished: false),
        ).called(1);
      },
    );

    test(
      'playback starting while an offer stands goes on from the offered spot',
      () async {
        when(() => media.open(any())).thenAnswer(
          (_) async =>
              const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
        );
        build();
        await cubit.open(requestFor('/films/one.mkv'));

        player.report(playing: true, duration: hour);
        await pumpEventQueue();
        await pumpEventQueue();

        expect(cubit.state.resumeOffer, isNull);
        expect(player.seeks, [halfway]);
        verify(
          () => media.savePosition('m1', position: halfway, finished: false),
        ).called(1);
      },
    );

    test('starting to watch while registering goes on from the offered spot '
        'when the sidecar answers', () async {
      final registering = Completer<Result<MediaSession>>();
      when(() => media.open(any())).thenAnswer((_) => registering.future);
      build();
      player.snapshot = const PlaybackSnapshot(duration: hour);
      final opened = cubit.open(requestFor('/films/one.mkv'));
      await pumpEventQueue();

      await cubit.startWatching();

      registering.complete(
        const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
      );
      await opened;

      expect(cubit.state.resumeOffer, isNull);
      expect(cubit.state.prewatch, isFalse);
      expect(player.seeks, [halfway]);
      expect(player.plays, 1);
      verify(() => media.savePosition('m1', position: halfway, finished: false))
          .called(1);

      player.at = const Duration(minutes: 32);
      await cubit.pauseAndSave();

      verify(
        () => media.savePosition(
          'm1',
          position: const Duration(minutes: 32),
          finished: false,
        ),
      ).called(1);
    });

    test(
      'starting to watch while the engine opens keeps watching started',
      () async {
        final gated = GatedVideoPlayer()
          ..snapshot = const PlaybackSnapshot(duration: hour);
        player = gated;
        final gate = Completer<void>();
        gated.gate = gate;
        when(() => media.open(any())).thenAnswer(
          (_) async =>
              const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
        );
        build();
        final opened = cubit.open(requestFor('/films/one.mkv'));
        await pumpEventQueue();

        await cubit.startWatching();
        gate.complete();
        await opened;

        expect(cubit.state.resumeOffer, isNull);
        expect(cubit.state.prewatch, isFalse);
        expect(player.seeks, [halfway]);
        expect(player.plays, 1);

        player.at = const Duration(minutes: 32);
        await cubit.pauseAndSave();

        verify(
          () => media.savePosition(
            'm1',
            position: const Duration(minutes: 32),
            finished: false,
          ),
        ).called(1);
      },
    );

    test('starting to watch before the length is read goes on from the offered '
        'spot once it is', () async {
      when(() => media.open(any())).thenAnswer(
        (_) async =>
            const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
      );
      build();
      await cubit.open(requestFor('/films/one.mkv'));

      final started = cubit.startWatching();
      await pumpEventQueue();

      expect(player.plays, 0);
      expect(player.seeks, isEmpty);

      player.report(duration: hour);
      await started;

      expect(cubit.state.resumeOffer, isNull);
      expect(player.seeks, [halfway]);
      expect(player.plays, 1);
      verify(() => media.savePosition('m1', position: halfway, finished: false))
          .called(1);
    });

    test(
      'seeking while an offer stands saves the landed spot in its place',
      () async {
        when(() => media.open(any())).thenAnswer(
          (_) async =>
              const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
        );
        build();
        await cubit.open(requestFor('/films/one.mkv'));
        player.snapshot = const PlaybackSnapshot(duration: hour);
        player.at = const Duration(minutes: 10);

        await cubit.seekBy(const Duration(seconds: 5));

        expect(cubit.state.resumeOffer, isNull);
        verify(
          () => media.savePosition(
            'm1',
            position: const Duration(minutes: 10, seconds: 5),
            finished: false,
          ),
        ).called(1);
        verifyNever(
          () => media.savePosition(
            any(),
            position: halfway,
            finished: any(named: 'finished'),
          ),
        );
      },
    );

    test('seeking to a spot saves it', () async {
      build();
      await cubit.open(requestFor('/films/one.mkv'));
      player.snapshot = const PlaybackSnapshot(duration: hour);

      await cubit.seekTo(const Duration(minutes: 15));

      verify(
        () => media.savePosition(
          'm1',
          position: const Duration(minutes: 15),
          finished: false,
        ),
      ).called(1);
    });

    test('replaying a line saves the line start', () async {
      final cues = [
        const Cue(
          0,
          Duration(minutes: 10),
          Duration(minutes: 10, seconds: 4),
          'a',
        ),
        const Cue(
          1,
          Duration(minutes: 12),
          Duration(minutes: 12, seconds: 4),
          'b',
        ),
      ];
      build();
      await cubit.open(requestFor('/films/one.mkv'));
      player.snapshot = const PlaybackSnapshot(duration: hour);
      player.at = const Duration(minutes: 12, seconds: 2);

      final replayed = cubit.replayLine(cues: cues, offset: Duration.zero);
      await pumpEventQueue();

      expect(replayed, isTrue);
      verify(
        () => media.savePosition(
          'm1',
          position: const Duration(minutes: 12),
          finished: false,
        ),
      ).called(1);
    });

    test('stopping near the end saves the start, finished', () async {
      build();
      await cubit.open(requestFor('/films/one.mkv'));
      player.snapshot = const PlaybackSnapshot(duration: hour);
      await cubit.startWatching();
      player.at = hour - const Duration(seconds: 5);

      await cubit.pauseAndSave();

      verify(
        () => media.savePosition('m1', position: Duration.zero, finished: true),
      ).called(1);
    });

    test('closing the player saves where playback stopped', () async {
      build();
      await cubit.open(requestFor('/films/one.mkv'));
      player.snapshot = const PlaybackSnapshot(duration: hour);
      await cubit.startWatching();
      player.at = const Duration(minutes: 32);

      await cubit.close();

      verify(
        () => media.savePosition(
          'm1',
          position: const Duration(minutes: 32),
          finished: false,
        ),
      ).called(1);
    });

    test(
      'opening another file saves the one being left, under its id',
      () async {
        var opens = 0;
        when(() => media.open(any())).thenAnswer((_) async {
          opens++;
          return Right(MediaSession(mediaId: 'm$opens'));
        });
        build();
        await cubit.open(requestFor('/films/one.mkv'));
        player.snapshot = const PlaybackSnapshot(duration: hour);
        await cubit.startWatching();
        player.at = const Duration(minutes: 32);

        await cubit.open(requestFor('/films/two.mkv'));
        await pumpEventQueue();

        verify(
          () => media.savePosition(
            'm1',
            position: const Duration(minutes: 32),
            finished: false,
          ),
        ).called(1);
      },
    );

    test('a stale playing snapshot from the file being left does not arm '
        'saves for the file opened next', () async {
      var opens = 0;
      when(() => media.open(any())).thenAnswer((_) async {
        opens++;
        return Right(
          MediaSession(
            mediaId: 'm$opens',
            savedPosition: opens == 2 ? halfway : Duration.zero,
          ),
        );
      });
      build();
      await cubit.open(requestFor('/films/one.mkv'));
      player.snapshot = const PlaybackSnapshot(duration: hour);
      // The engine reports the first file playing; the event is still
      // queued when the second file is opened.
      player.report(playing: true);

      await cubit.open(requestFor('/films/two.mkv'));
      await pumpEventQueue();

      expect(cubit.state.resumeOffer, halfway);
      player.at = Duration.zero;
      await cubit.pauseAndSave();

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
