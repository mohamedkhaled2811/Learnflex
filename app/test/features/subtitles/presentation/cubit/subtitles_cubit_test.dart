import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/loaded_cues.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/repositories/subtitle_repository.dart';
import 'package:learnflex/features/subtitles/domain/usecases/pick_default_source.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_cubit.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_state.dart';
import 'package:mocktail/mocktail.dart';

class FakeSubtitles extends Mock implements SubtitleRepository {}

class FakePicker extends Mock implements SubtitleFilePicker {}

const labels = (subtitles: 'Subtitles', allFiles: 'All files');

const english = SubtitleSource(
  kind: SubtitleSourceKind.external,
  locator: '/films/one.en.srt',
  lang: 'en',
  codec: 'srt',
  title: 'one.en.srt',
);

const arabic = SubtitleSource(
  kind: SubtitleSourceKind.external,
  locator: '/films/one.ar.srt',
  lang: 'ar',
  codec: 'srt',
  title: 'one.ar.srt',
);

const spoken = SubtitleSource(
  kind: SubtitleSourceKind.whisper,
  locator: 'whisper-1',
  lang: 'en',
);

Cue cue(int index) => Cue(
  index,
  Duration(milliseconds: index * 1000),
  Duration(milliseconds: index * 1000 + 900),
  'line $index',
);

LoadedCues loaded(int id, int lines) =>
    LoadedCues(sourceId: id, cues: [for (var i = 0; i < lines; i++) cue(i)]);

void main() {
  late FakeSubtitles subtitles;
  late FakePicker picker;
  late SubtitlesCubit cubit;

  setUpAll(() {
    registerFallbackValue(
      const SubtitleSource(
        kind: SubtitleSourceKind.external,
        locator: 'fallback',
      ),
    );
    registerFallbackValue(const (subtitles: 'fallback', allFiles: 'fallback'));
    registerFallbackValue(Duration.zero);
  });

  setUp(() {
    subtitles = FakeSubtitles();
    picker = FakePicker();
    when(
      () => subtitles.loadCues(
        mediaId: any(named: 'mediaId'),
        source: any(named: 'source'),
      ),
    ).thenAnswer((_) async => Right(loaded(7, 2)));
    when(
      () => subtitles.saveOffset(
        mediaId: any(named: 'mediaId'),
        offset: any(named: 'offset'),
      ),
    ).thenAnswer((_) async => const Right(unit));
    when(() => picker.pick(any())).thenAnswer((_) async => null);
    cubit = SubtitlesCubit(subtitles, picker, const PickDefaultSource());
  });

  tearDown(() => cubit.close());

  group('the main line', () {
    test('loads, and says how many lines it has', () async {
      await cubit.selectSource(english, mediaId: 'm1');

      expect(cubit.state.status, const SubtitleLinesLoaded(2));
      expect(cubit.state.sourceId, 7);
      expect(cubit.state.cues, hasLength(2));
    });

    test('says it is loading while the request is out', () async {
      final pending = cubit.selectSource(english, mediaId: 'm1');

      expect(cubit.state.status, const SubtitleLoading());
      expect(cubit.state.cues, isEmpty);
      await pending;
    });

    test(
      'a track still being read is put on screen as it arrives, and its lines '
      'reach the playhead before the read is over',
      () async {
        final answers = <Result<LoadedCues>>[
          const Right(
            LoadedCues(
              cues: [
                Cue(0, Duration.zero, Duration(milliseconds: 900), 'line 0'),
                Cue(
                  1,
                  Duration(milliseconds: 1000),
                  Duration(milliseconds: 1900),
                  'line 1',
                ),
              ],
              ready: false,
              progress: 0.3,
            ),
          ),
          Right(LoadedCues(sourceId: 7, cues: [cue(2), cue(3)])),
        ];
        final askedFrom = <int>[];
        when(
          () => subtitles.loadCues(
            mediaId: any(named: 'mediaId'),
            source: any(named: 'source'),
            since: any(named: 'since'),
          ),
        ).thenAnswer((call) async {
          askedFrom.add(call.namedArguments[#since] as int);
          return answers.removeAt(0);
        });
        final statuses = <SubtitleStatus?>[];
        final watching = cubit.stream.listen((state) => statuses.add(state.status));

        final loaded = await cubit.selectSource(english, mediaId: 'm1');
        await pumpEventQueue();
        await watching.cancel();

        expect(askedFrom, [0, 2], reason: 'the second ask wants only the new lines');
        expect(cubit.state.cues.map((c) => c.index), [0, 1, 2, 3]);
        expect(cubit.state.sourceId, 7);
        expect(cubit.state.status, const SubtitleLinesLoaded(4));
        expect(
          statuses,
          [
            isA<SubtitleLoading>(),
            const SubtitleLinesLoaded(2),
            const SubtitleLinesLoaded(4),
          ],
          reason: 'the first lines are already what watching reaches, so their '
              'arrival is said as loaded, not as a read in progress',
        );
        expect(loaded?.ready, isTrue);
      },
    );

    test('switching mid-film keeps the old line until the new one is read past it', () async {
      await cubit.selectSource(english, mediaId: 'm1');
      final before = cubit.state.cues;
      final answers = <Result<LoadedCues>>[
        const Right(
          LoadedCues(
            cues: [Cue(0, Duration.zero, Duration(minutes: 2), 'arabic 0')],
            ready: false,
            progress: 0.1,
          ),
        ),
        const Right(
          LoadedCues(
            cues: [Cue(1, Duration(minutes: 30), Duration(minutes: 31), 'arabic 30')],
            ready: false,
            progress: 0.5,
          ),
        ),
        const Right(
          LoadedCues(
            sourceId: 8,
            cues: [Cue(2, Duration(minutes: 40), Duration(minutes: 41), 'arabic 40')],
          ),
        ),
      ];
      when(
        () => subtitles.loadCues(
          mediaId: any(named: 'mediaId'),
          source: any(named: 'source'),
          since: any(named: 'since'),
        ),
      ).thenAnswer((_) async => answers.removeAt(0));
      final seen = <List<Cue>>[];
      final watcher = cubit.stream.listen((state) => seen.add(state.cues));
      final statuses = <SubtitleStatus?>[];
      final watching = cubit.stream.listen((state) => statuses.add(state.status));

      await cubit.selectSource(
        arabic,
        mediaId: 'm1',
        at: const Duration(minutes: 20),
      );
      await pumpEventQueue();
      await watcher.cancel();
      await watching.cancel();

      expect(seen.first, before, reason: 'an unread track has nothing to show yet');
      expect(
        seen.any((lines) => lines.length == 2 && lines.last.text == 'arabic 30'),
        isTrue,
        reason: 'it takes the screen once it has been read past the playhead',
      );
      expect(cubit.state.cues, hasLength(3));
      expect(
        statuses,
        [
          isA<SubtitleLoading>(),
          const SubtitlePreparing(0.1),
          const SubtitleLinesLoaded(2),
          const SubtitleLinesLoaded(3),
        ],
        reason: 'the share shows until the new track reaches the playhead, and '
            'from there the status says loaded',
      );
    });

    test('the line on screen stays while another track is read', () async {
      await cubit.selectSource(english, mediaId: 'm1');
      final before = cubit.state.cues;
      when(
        () => subtitles.loadCues(
          mediaId: any(named: 'mediaId'),
          source: any(named: 'source'),
          since: any(named: 'since'),
        ),
      ).thenAnswer((_) => Completer<Result<LoadedCues>>().future);

      unawaited(cubit.selectSource(arabic, mediaId: 'm1'));
      await pumpEventQueue();

      expect(cubit.state.source, arabic);
      expect(cubit.state.status, const SubtitleLoading());
      expect(cubit.state.cues, before, reason: 'a blank line is worse than the old one');
    });

    test('a source with nothing in it is empty, not zero', () async {
      when(
        () => subtitles.loadCues(
          mediaId: any(named: 'mediaId'),
          source: any(named: 'source'),
        ),
      ).thenAnswer((_) async => Right(LoadedCues(sourceId: 7, cues: [])));

      await cubit.selectSource(english, mediaId: 'm1');

      expect(cubit.state.status, const SubtitleEmpty());
    });

    test('a failure carries the sidecar’s own message, not its type', () async {
      when(
        () => subtitles.loadCues(
          mediaId: any(named: 'mediaId'),
          source: any(named: 'source'),
        ),
      ).thenAnswer(
        (_) async => const Left(ServerFailure(status: 503, message: 'boom')),
      );

      await cubit.selectSource(english, mediaId: 'm1');

      expect(cubit.state.status, const SubtitleLoadFailed('boom'));
    });

    test('turned off there is no line and nothing to say', () async {
      await cubit.selectSource(english, mediaId: 'm1');

      await cubit.selectSource(null);

      expect(cubit.state.source, isNull);
      expect(cubit.state.cues, isEmpty);
      expect(cubit.state.status, isNull);
      // The loaded id stays, so a card already in the panel can still be saved.
      expect(cubit.state.sourceId, 7);
    });

    test('a source the menu did not have joins it', () async {
      const picked = SubtitleSource(
        kind: SubtitleSourceKind.external,
        locator: '/films/picked.srt',
        codec: 'srt',
        title: 'picked.srt',
      );
      when(() => picker.pick(any())).thenAnswer((_) async => picked);

      await cubit.loadExternalSubtitleFile(labels, mediaId: 'm1');
      await cubit.loadExternalSubtitleFile(labels, mediaId: 'm1');

      expect(cubit.state.sources, [picked]);
    });

    test('a cancelled dialog changes nothing at all', () async {
      await cubit.loadExternalSubtitleFile(labels, mediaId: 'm1');

      expect(cubit.state.sources, isEmpty);
      expect(cubit.state.source, isNull);
      verifyNever(
        () => subtitles.loadCues(
          mediaId: any(named: 'mediaId'),
          source: any(named: 'source'),
        ),
      );
    });

    test(
      'with no media there is nothing to load, but the line is still chosen',
      () async {
        await cubit.selectSource(english);

        expect(cubit.state.source, english);
        expect(cubit.state.status, const SubtitleLoading());
        expect(cubit.state.cues, isEmpty);
      },
    );
  });

  group('a reply that arrives too late', () {
    /// Loads that hold the first request open, so a test can let it land late.
    Completer<Result<LoadedCues>>? firstLoad;
    var calls = 0;

    setUp(() {
      firstLoad = null;
      calls = 0;
      when(
        () => subtitles.loadCues(
          mediaId: any(named: 'mediaId'),
          source: any(named: 'source'),
        ),
      ).thenAnswer((_) {
        calls++;
        if (calls == 1) {
          firstLoad = Completer<Result<LoadedCues>>();
          return firstLoad!.future;
        }
        return Future.value(Right(loaded(7, 2)));
      });
    });

    test('the main line drops one a newer source has replaced', () async {
      final stale = cubit.selectSource(english, mediaId: 'm1');
      await cubit.selectSource(arabic, mediaId: 'm1');
      expect(cubit.state.source, arabic);

      // The reply the sidecar had for the first source lands after the second.
      firstLoad!.complete(Right(loaded(99, 5)));
      await stale;

      expect(cubit.state.source, arabic);
      expect(cubit.state.sourceId, 7);
      expect(cubit.state.cues, hasLength(2));
    });

    test('the second line drops one a newer source has replaced', () async {
      final stale = cubit.selectNative(english, mediaId: 'm1');
      await cubit.selectNative(arabic, mediaId: 'm1');

      firstLoad!.complete(Right(loaded(99, 5)));
      await stale;

      expect(cubit.state.nativeSource, arabic);
      expect(cubit.state.nativeCues, hasLength(2));
    });

    test('a new file drops what the last one had in flight', () async {
      final stale = cubit.selectSource(english, mediaId: 'm1');

      cubit.clear();
      firstLoad!.complete(Right(loaded(99, 5)));
      await stale;

      expect(cubit.state.source, isNull);
      expect(cubit.state.cues, isEmpty);
      expect(cubit.state.sourceId, isNull);
    });

    test('the two lines do not cancel each other', () async {
      final pending = cubit.sourcesLoaded(
        [english, arabic],
        offset: Duration.zero,
        targetLang: 'en',
        nativeLang: 'ar',
        mediaId: 'm1',
      );
      firstLoad!.complete(Right(loaded(7, 2)));
      await pending;
      await pumpEventQueue(); // the second line is read once the first one is done

      expect(cubit.state.source, english);
      expect(cubit.state.nativeSource, arabic);
      expect(cubit.state.cues, isNotEmpty);
      expect(cubit.state.nativeCues, isNotEmpty);
    });
  });

  group('a new file', () {
    test('the shift survives a switch; everything else goes', () async {
      await cubit.selectSource(english, mediaId: 'm1');
      cubit.toggleBlur();
      cubit.toggleNativeLine();
      await cubit.shiftOffset(200);

      cubit.clear();

      expect(cubit.state.blur, isTrue);
      expect(cubit.state.showNative, isFalse);
      expect(cubit.state.offset, Duration.zero);
    });

    test(
      'the two defaults are the target language, then the learner’s own',
      () async {
        await cubit.sourcesLoaded(
          [spoken, arabic, english],
          offset: const Duration(milliseconds: 250),
          targetLang: 'en',
          nativeLang: 'ar',
          mediaId: 'm1',
        );

        expect(cubit.state.sources, [spoken, arabic, english]);
        expect(cubit.state.offset, const Duration(milliseconds: 250));
        expect(cubit.state.source, english);
        expect(cubit.state.nativeSource, arabic);
      },
    );
  });

  group('the shift', () {
    test('takes the delta and says the new total', () async {
      await cubit.shiftOffset(100);
      expect(cubit.state.offset, const Duration(milliseconds: 100));
      expect(
        cubit.state.status,
        const SubtitleShifted(Duration(milliseconds: 100)),
      );

      await cubit.shiftOffset(-100);
      expect(cubit.state.offset, Duration.zero);
      expect(cubit.state.status, const SubtitleShifted(Duration.zero));

      await cubit.shiftOffset(-100);
      expect(cubit.state.offset, const Duration(milliseconds: -100));
    });

    test('is saved as the new total, not the delta', () async {
      await cubit.shiftOffset(100, mediaId: 'm1');

      verify(
        () => subtitles.saveOffset(
          mediaId: 'm1',
          offset: const Duration(milliseconds: 100),
        ),
      ).called(1);
    });

    test('with no media it moves the line and saves nothing', () async {
      await cubit.shiftOffset(100);

      expect(cubit.state.offset, const Duration(milliseconds: 100));
      verifyNever(
        () => subtitles.saveOffset(
          mediaId: any(named: 'mediaId'),
          offset: any(named: 'offset'),
        ),
      );
    });
  });

  group('the two display toggles', () {
    test('flip the second line both ways and touch nothing else', () {
      final before = cubit.state;
      cubit.toggleNativeLine();
      expect(cubit.state.showNative, isFalse);
      expect(cubit.state.cues, before.cues);

      cubit.toggleNativeLine();
      expect(cubit.state.showNative, isTrue);
    });

    test('flip the blur both ways and touch nothing else', () {
      cubit.toggleBlur();
      expect(cubit.state.blur, isTrue);

      cubit.toggleBlur();
      expect(cubit.state.blur, isFalse);
    });
  });

  group('speech recognition', () {
    test('running says its own label', () {
      cubit.speechRunning('Recognizing speech… 34%');
      expect(
        cubit.state.status,
        const SubtitleSpeechRunning('Recognizing speech… 34%'),
      );
    });

    test('finished says why', () {
      cubit.speechFailed('no model');
      expect(cubit.state.status, const SubtitleSpeechFailed('no model'));
    });

    test('a finished transcription is loaded as the main line', () async {
      await cubit.selectSource(spoken, mediaId: 'm1');

      expect(cubit.state.source, spoken);
      expect(cubit.state.sources, [spoken]);
    });
  });

  group('the second line', () {
    test('loads on its own and leaves the status line alone', () async {
      await cubit.selectSource(english, mediaId: 'm1');
      final status = cubit.state.status;

      await cubit.selectNative(arabic, mediaId: 'm1');

      expect(cubit.state.nativeCues, isNotEmpty);
      expect(cubit.state.status, status);
    });

    test('a failure is silent', () async {
      when(
        () => subtitles.loadCues(
          mediaId: any(named: 'mediaId'),
          source: any(named: 'source'),
        ),
      ).thenAnswer(
        (_) async => const Left(ServerFailure(status: 503, message: 'boom')),
      );

      await cubit.selectNative(arabic, mediaId: 'm1');

      expect(cubit.state.nativeCues, isEmpty);
      expect(cubit.state.status, isNull);
    });

    test('turned off there is no second line', () async {
      await cubit.selectNative(arabic, mediaId: 'm1');

      await cubit.selectNative(null);

      expect(cubit.state.nativeSource, isNull);
      expect(cubit.state.nativeCues, isEmpty);
    });
  });
}
