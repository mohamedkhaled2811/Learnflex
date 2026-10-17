import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/entities/transcription.dart';
import 'package:learnflex/features/subtitles/domain/repositories/transcription_repository.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/transcription_cubit.dart';
import 'package:mocktail/mocktail.dart';

class FakeTranscriptions extends Mock implements TranscriptionRepository {}

final made = SubtitleSource(
  kind: SubtitleSourceKind.whisper,
  locator: 'w1',
  lang: 'en',
);

void main() {
  late FakeTranscriptions transcriptions;
  late StreamController<Result<TranscriptionEvent>> events;
  late TranscriptionCubit cubit;

  setUp(() {
    transcriptions = FakeTranscriptions();
    events = StreamController<Result<TranscriptionEvent>>.broadcast();
    when(
      () => transcriptions.start(any()),
    ).thenAnswer((_) async => const Right(TranscriptionStarted(done: false)));
    when(() => transcriptions.events(any())).thenAnswer((_) => events.stream);
    when(() => transcriptions.cancel(any()))
        .thenAnswer((_) async => const Right(unit));
    cubit = TranscriptionCubit(transcriptions, mediaId: 'm1');
  });

  tearDown(() async {
    await cubit.close();
    // Closing the cubit cancelled the subscription, so the controller has no
    // listener left and its own close would never complete.
    unawaited(events.close());
  });

  test('start is running at once, and listens for what comes next', () async {
    final running = cubit.start();

    expect(cubit.state.running, isTrue);

    await running;

    verify(() => transcriptions.start('m1')).called(1);
    verify(() => transcriptions.events('m1')).called(1);
  });

  test(
    'a film recognized before answers with its track and nothing to listen for',
    () async {
      when(() => transcriptions.start(any())).thenAnswer(
        (_) async => Right(TranscriptionStarted(done: true, source: made)),
      );

      await cubit.start();

      expect(cubit.state.running, isFalse);
      expect(cubit.state.source, made);
      verifyNever(() => transcriptions.events(any()));
    },
  );

  test('progress moves the bar and keeps the estimate', () async {
    await cubit.start();

    events.add(
      const Right(
        TranscriptionProgress(
          step: TranscriptionStep.recognize,
          progress: 0.34,
          secondsLeft: 300,
        ),
      ),
    );
    await pumpEventQueue();

    expect(cubit.state.progress, 0.34);
    expect(cubit.state.secondsLeft, 300);
    expect(cubit.state.step, TranscriptionStep.recognize);
  });

  test('a download carries no estimate', () async {
    await cubit.start();

    events.add(
      const Right(
        TranscriptionProgress(step: TranscriptionStep.download, progress: 0.5),
      ),
    );
    await pumpEventQueue();

    expect(cubit.state.step, TranscriptionStep.download);
    expect(cubit.state.secondsLeft, isNull);
  });

  test(
    'finishing puts the track in the state rather than in a callback',
    () async {
      await cubit.start();

      events.add(Right(TranscriptionSucceeded(made)));
      await pumpEventQueue();

      expect(cubit.state.running, isFalse);
      expect(cubit.state.source, made);
      expect(cubit.state.finished, isTrue);
      expect(cubit.state.failed, isFalse);
    },
  );

  test('a failure stops it and says why', () async {
    await cubit.start();

    events.add(const Right(TranscriptionFailed('no model for this size')));
    await pumpEventQueue();

    expect(cubit.state.running, isFalse);
    expect(cubit.state.error, 'no model for this size');
    expect(cubit.state.failed, isTrue);
    expect(cubit.state.finished, isFalse);
  });

  test('a failure that says nothing is still a failure', () async {
    await cubit.start();

    events.add(const Right(TranscriptionFailed(null)));
    await pumpEventQueue();

    expect(cubit.state.failed, isTrue);
    expect(cubit.state.error, isNull);
  });

  test('being stopped leaves nothing to report', () async {
    await cubit.start();

    events.add(const Right(TranscriptionStopped()));
    await pumpEventQueue();

    expect(cubit.state.running, isFalse);
    expect(cubit.state.error, isNull);
    expect(cubit.state.failed, isFalse);
    expect(cubit.state.finished, isFalse);
  });

  test('a stream that breaks stops it and says why', () async {
    await cubit.start();

    events.addError(const SocketException('connection refused'));
    await pumpEventQueue();

    expect(cubit.state.running, isFalse);
    expect(cubit.state.error, isNotNull);
  });

  test('a start that fails never listens', () async {
    when(() => transcriptions.start(any())).thenAnswer(
      (_) async => const Left(ServerFailure(status: 500, message: 'nope')),
    );

    await cubit.start();

    expect(cubit.state.running, isFalse);
    expect(cubit.state.error, 'nope');
    verifyNever(() => transcriptions.events(any()));
  });

  test('cancel stops the sidecar job only while one is running', () async {
    await cubit.start();

    await cubit.cancel();
    verify(() => transcriptions.cancel('m1')).called(1);

    await cubit.cancel();
    verifyNever(() => transcriptions.cancel(any()));
  });

  test('a track already made is not offered again', () async {
    when(() => transcriptions.start(any())).thenAnswer(
      (_) async => Right(TranscriptionStarted(done: true, source: made)),
    );
    await cubit.start();

    expect(cubit.state.source, made);
  });

  test('starting again is a new run, whatever the last one left', () async {
    when(() => transcriptions.start(any())).thenAnswer(
      (_) async => Right(TranscriptionStarted(done: true, source: made)),
    );
    await cubit.start();
    expect(cubit.state.finished, isTrue);

    when(
      () => transcriptions.start(any()),
    ).thenAnswer((_) async => const Right(TranscriptionStarted(done: false)));
    await cubit.start();

    expect(cubit.state.running, isTrue);
    expect(cubit.state.finished, isFalse);
    expect(cubit.state.failed, isFalse);
  });
}
