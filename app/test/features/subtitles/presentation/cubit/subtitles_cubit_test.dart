import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_load_update.dart';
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

SubtitleLoadUpdate update(
  int? id,
  List<Cue> cues, {
  bool complete = true,
  double progress = 1,
  Duration? readThrough,
}) => SubtitleLoadUpdate(
  sourceId: id,
  cues: cues,
  isComplete: complete,
  progress: progress,
  readThrough: readThrough,
);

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
      () => subtitles.watchCues(
        mediaId: any(named: 'mediaId'),
        source: any(named: 'source'),
      ),
    ).thenAnswer((_) => Stream.value(Right(update(7, [cue(0), cue(1)]))));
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

    test('streams partial cues before returning the complete track', () async {
      final answers = <Result<SubtitleLoadUpdate>>[
        Right(
          update(
            null,
            [
              const Cue(
                0,
                Duration.zero,
                Duration(milliseconds: 900),
                'line 0',
              ),
              const Cue(
                1,
                Duration(milliseconds: 1000),
                Duration(milliseconds: 1900),
                'line 1',
              ),
            ],
            complete: false,
            progress: 0.3,
            readThrough: const Duration(seconds: 10),
          ),
        ),
        Right(update(7, [cue(2), cue(3)])),
      ];
      when(
        () => subtitles.watchCues(
          mediaId: any(named: 'mediaId'),
          source: any(named: 'source'),
        ),
      ).thenAnswer((_) => Stream.fromIterable(answers));
      final statuses = <SubtitleStatus?>[];
      final watching = cubit.stream.listen(
        (state) => statuses.add(state.status),
      );

      final result = await cubit.selectSource(english, mediaId: 'm1');
      await watching.cancel();

      expect(cubit.state.cues.map((c) => c.index), [0, 1, 2, 3]);
      expect(cubit.state.sourceId, 7);
      expect(cubit.state.status, const SubtitleLinesLoaded(4));
      expect(statuses, [
        isA<SubtitleLoading>(),
        const SubtitleLinesLoaded(2),
        const SubtitleLinesLoaded(4),
      ]);
      expect(result?.sourceId, 7);
    });

    test(
      'switching waits for read coverage, not a later cue timestamp',
      () async {
        await cubit.selectSource(english, mediaId: 'm1');
        final before = cubit.state.cues;
        final answers = <Result<SubtitleLoadUpdate>>[
          Right(
            update(
              null,
              [const Cue(0, Duration.zero, Duration(minutes: 2), 'arabic 0')],
              complete: false,
              progress: 0.1,
              readThrough: const Duration(minutes: 10),
            ),
          ),
          Right(
            update(
              null,
              const [],
              complete: false,
              progress: 0.5,
              readThrough: const Duration(minutes: 30),
            ),
          ),
          Right(
            update(8, [
              const Cue(
                1,
                Duration(minutes: 40),
                Duration(minutes: 41),
                'arabic 40',
              ),
            ]),
          ),
        ];
        when(
          () => subtitles.watchCues(
            mediaId: any(named: 'mediaId'),
            source: any(named: 'source'),
          ),
        ).thenAnswer((_) => Stream.fromIterable(answers));
        final seen = <List<Cue>>[];
        final watcher = cubit.stream.listen((state) => seen.add(state.cues));
        final statuses = <SubtitleStatus?>[];
        final watching = cubit.stream.listen(
          (state) => statuses.add(state.status),
        );

        await cubit.selectSource(
          arabic,
          mediaId: 'm1',
          at: const Duration(minutes: 20),
        );
        await watcher.cancel();
        await watching.cancel();

        expect(seen.first, before);
        expect(
          seen.any(
            (lines) => lines.length == 1 && lines.single.text == 'arabic 0',
          ),
          isTrue,
        );
        expect(cubit.state.cues, hasLength(2));
        expect(statuses, [
          isA<SubtitleLoading>(),
          const SubtitlePreparing(0.1),
          const SubtitleLinesLoaded(1),
          const SubtitleLinesLoaded(2),
        ]);
      },
    );

    test('the line on screen stays while another track is read', () async {
      await cubit.selectSource(english, mediaId: 'm1');
      final before = cubit.state.cues;
      when(
        () => subtitles.watchCues(
          mediaId: any(named: 'mediaId'),
          source: any(named: 'source'),
        ),
      ).thenAnswer(
        (_) =>
            Stream.fromFuture(Completer<Result<SubtitleLoadUpdate>>().future),
      );

      unawaited(cubit.selectSource(arabic, mediaId: 'm1'));
      await pumpEventQueue();

      expect(cubit.state.source, arabic);
      expect(cubit.state.status, const SubtitleLoading());
      expect(
        cubit.state.cues,
        before,
        reason: 'old cues remain during the load',
      );
    });

    test('a source with nothing in it is empty, not zero', () async {
      when(
        () => subtitles.watchCues(
          mediaId: any(named: 'mediaId'),
          source: any(named: 'source'),
        ),
      ).thenAnswer((_) => Stream.value(Right(update(7, const []))));

      await cubit.selectSource(english, mediaId: 'm1');

      expect(cubit.state.status, const SubtitleEmpty());
    });

    test('a failure carries the sidecar’s own message, not its type', () async {
      when(
        () => subtitles.watchCues(
          mediaId: any(named: 'mediaId'),
          source: any(named: 'source'),
        ),
      ).thenAnswer(
        (_) => Stream.value(
          const Left(ServerFailure(status: 503, message: 'boom')),
        ),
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
      // The source ID remains available for saved cards.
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
        () => subtitles.watchCues(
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
    StreamController<Result<SubtitleLoadUpdate>>? firstLoad;
    var calls = 0;

    void finishFirst(int id, int lines) {
      firstLoad!
        ..add(Right(update(id, [for (var i = 0; i < lines; i++) cue(i)])))
        ..close();
    }

    setUp(() {
      firstLoad = null;
      calls = 0;
      when(
        () => subtitles.watchCues(
          mediaId: any(named: 'mediaId'),
          source: any(named: 'source'),
        ),
      ).thenAnswer((_) {
        calls++;
        if (calls == 1) {
          firstLoad = StreamController<Result<SubtitleLoadUpdate>>();
          return firstLoad!.stream;
        }
        return Stream.value(Right(update(7, [cue(0), cue(1)])));
      });
    });

    test('the main line drops one a newer source has replaced', () async {
      final stale = cubit.selectSource(english, mediaId: 'm1');
      await cubit.selectSource(arabic, mediaId: 'm1');
      expect(cubit.state.source, arabic);

      finishFirst(99, 5);
      await stale;

      expect(cubit.state.source, arabic);
      expect(cubit.state.sourceId, 7);
      expect(cubit.state.cues, hasLength(2));
    });

    test('the second line drops one a newer source has replaced', () async {
      final stale = cubit.selectNative(english, mediaId: 'm1');
      await cubit.selectNative(arabic, mediaId: 'm1');

      finishFirst(99, 5);
      await stale;

      expect(cubit.state.nativeSource, arabic);
      expect(cubit.state.nativeCues, hasLength(2));
    });

    test('a new file drops what the last one had in flight', () async {
      final stale = cubit.selectSource(english, mediaId: 'm1');

      cubit.clear();
      finishFirst(99, 5);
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
      finishFirst(7, 2);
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

    test('closing before the second line starts drops it', () async {
      final loaded = cubit.sourcesLoaded(
        [english, arabic],
        offset: Duration.zero,
        targetLang: 'en',
        nativeLang: 'ar',
        mediaId: 'm1',
      );

      await cubit.close();
      await loaded;
      await pumpEventQueue();
    });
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
        () => subtitles.watchCues(
          mediaId: any(named: 'mediaId'),
          source: any(named: 'source'),
        ),
      ).thenAnswer(
        (_) => Stream.value(
          const Left(ServerFailure(status: 503, message: 'boom')),
        ),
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
