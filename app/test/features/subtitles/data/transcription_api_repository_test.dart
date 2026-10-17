import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/error/sidecar_exception.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/subtitles/data/transcription_api_repository.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/entities/transcription.dart';
import 'package:mocktail/mocktail.dart';

class FakeSidecar extends Mock implements SidecarClient {}

void main() {
  late FakeSidecar sidecar;
  late TranscriptionApiRepository transcriptions;

  setUp(() {
    sidecar = FakeSidecar();
    transcriptions = TranscriptionApiRepository(sidecar);
  });

  test('start asks for one film', () async {
    when(() => sidecar.send(any(), any(), any())).thenAnswer(
      (_) async => {'status': 'queued'},
    );

    expect(
      await transcriptions.start('m1'),
      const Right(TranscriptionStarted(done: false)),
    );
    verify(
      () => sidecar.send('POST', '/transcribe', {'media_id': 'm1'}),
    ).called(1);
  });

  test('a film recognized before answers with its track', () async {
    when(() => sidecar.send(any(), any(), any())).thenAnswer(
      (_) async => {
        'status': 'done',
        'source': {
          'kind': 'whisper',
          'locator': 'w1',
          'lang': 'en',
          'title': 'Auto (English)',
        },
      },
    );

    final started = (await transcriptions.start('m1')) as Right;
    expect(started.value.done, isTrue);
    expect(started.value.source?.kind, SubtitleSourceKind.whisper);
  });

  test('one line of the stream is one value', () async {
    when(() => sidecar.events(any())).thenAnswer(
      (_) => Stream.fromIterable([
        {'type': 'progress', 'step': 'recognize', 'progress': 0.5},
        {'type': 'status', 'status': 'done'},
      ]),
    );

    expect(await transcriptions.events('m1').toList(), [
      const Right<Failure, TranscriptionEvent>(
        TranscriptionProgress(
          step: TranscriptionStep.recognize,
          progress: 0.5,
        ),
      ),
      // A done with no track of its own is "finished, nothing to load".
      const Right<Failure, TranscriptionEvent>(TranscriptionSucceeded(null)),
    ]);
  });

  test('a stream that breaks is a failure on the stream, not a throw', () async {
    when(() => sidecar.events(any())).thenAnswer(
      (_) => Stream<Map<String, dynamic>>.multi((stream) {
        stream.addError(const SidecarException(503, 'the sidecar went away'));
        stream.close();
      }),
    );

    expect(await transcriptions.events('m1').toList(), [
      isA<Left<Failure, TranscriptionEvent>>(),
    ]);
  });

  test('cancel stops the job and nothing else', () async {
    when(() => sidecar.send(any(), any())).thenAnswer((_) async => {});

    expect(await transcriptions.cancel('m1'), const Right(unit));
    verify(
      () => sidecar.send('POST', '/transcribe/m1/cancel'),
    ).called(1);
  });

  test('a sidecar error arrives as a Failure', () async {
    when(() => sidecar.send(any(), any(), any())).thenThrow(
      const SidecarException(500, 'Internal Server Error'),
    );

    expect(
      await transcriptions.start('m1'),
      const Left(ServerFailure(status: 500, message: 'Internal Server Error')),
    );
  });
}