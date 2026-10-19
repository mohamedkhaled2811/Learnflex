import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/error/sidecar_exception.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/subtitles/data/subtitles_api_repository.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_load_update.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:mocktail/mocktail.dart';

class FakeSidecar extends Mock implements SidecarClient {}

Map<String, dynamic> cueJson(int index, int fromMs, int toMs) => {
  'index': index,
  'start_ms': fromMs,
  'end_ms': toMs,
  'text': 'line $index',
};

void main() {
  const source = SubtitleSource(
    kind: SubtitleSourceKind.external,
    locator: '/films/one.en.srt',
    lang: 'en',
    codec: 'srt',
    title: 'one.en.srt',
  );

  late FakeSidecar sidecar;
  late SubtitlesApiRepository repository;

  setUp(() {
    sidecar = FakeSidecar();
    repository = SubtitlesApiRepository(sidecar);
  });

  test('a source is loaded with the body the sidecar expects', () async {
    when(() => sidecar.send(any(), any(), any())).thenAnswer(
      (_) async => {
        'source_id': 7,
        'cues': [cueJson(0, 0, 1000), cueJson(1, 1000, 2000)],
      },
    );

    final updates = await repository
        .watchCues(mediaId: 'm1', source: source)
        .toList();
    final result = updates.single;

    verify(
      () => sidecar.send('POST', '/subtitles/load', {
        'media_id': 'm1',
        'kind': 'external',
        'locator': '/films/one.en.srt',
        'codec': 'srt',
        'lang': 'en',
        'since': 0,
      }),
    ).called(1);
    expect(
      result,
      Right<Failure, SubtitleLoadUpdate>(
        const SubtitleLoadUpdate(
          sourceId: 7,
          cues: [
            Cue(0, Duration.zero, Duration(milliseconds: 1000), 'line 0'),
            Cue(
              1,
              Duration(milliseconds: 1000),
              Duration(milliseconds: 2000),
              'line 1',
            ),
          ],
          isComplete: true,
          progress: 1,
        ),
      ),
    );
  });

  test('polls until complete and advances the cue cursor', () async {
    var calls = 0;
    when(() => sidecar.send(any(), any(), any())).thenAnswer((_) async {
      calls++;
      return calls == 1
          ? {
              'source_id': null,
              'cues': [cueJson(0, 0, 1000)],
              'ready': false,
              'progress': 0.4,
              'read_through_ms': 45_000,
            }
          : {
              'source_id': 7,
              'cues': [cueJson(1, 1000, 2000)],
              'ready': true,
              'progress': 1,
              'read_through_ms': 90_000,
            };
    });

    final updates = await repository
        .watchCues(mediaId: 'm1', source: source)
        .toList();

    expect(updates, hasLength(2));
    expect(
      updates.first,
      const Right<Failure, SubtitleLoadUpdate>(
        SubtitleLoadUpdate(
          cues: [Cue(0, Duration.zero, Duration(milliseconds: 1000), 'line 0')],
          isComplete: false,
          progress: 0.4,
          readThrough: Duration(seconds: 45),
        ),
      ),
    );
    expect(updates.last, isA<Right<Failure, SubtitleLoadUpdate>>());
    verify(
      () => sidecar.send('POST', '/subtitles/load', {
        'media_id': 'm1',
        'kind': 'external',
        'locator': '/films/one.en.srt',
        'codec': 'srt',
        'lang': 'en',
        'since': 0,
      }),
    ).called(1);
    verify(
      () => sidecar.send('POST', '/subtitles/load', {
        'media_id': 'm1',
        'kind': 'external',
        'locator': '/films/one.en.srt',
        'codec': 'srt',
        'lang': 'en',
        'since': 1,
      }),
    ).called(1);
  });

  test('a repeat watch asks the sidecar again and nothing is cached', () async {
    when(() => sidecar.send(any(), any(), any()))
        .thenAnswer((_) async => {'source_id': 7, 'cues': <dynamic>[]});

    await repository.watchCues(mediaId: 'm1', source: source).toList();
    await repository.watchCues(mediaId: 'm1', source: source).toList();

    verify(() => sidecar.send('POST', '/subtitles/load', any())).called(2);
  });

  test('a sidecar error arrives as a Failure with its own message', () async {
    when(() => sidecar.send(any(), any(), any()))
        .thenThrow(const SidecarException(503, 'the sidecar is not ready'));

    expect(
      await repository.watchCues(mediaId: 'm1', source: source).toList(),
      const [
        Left<Failure, SubtitleLoadUpdate>(
          ServerFailure(status: 503, message: 'the sidecar is not ready'),
        ),
      ],
    );
  });

  test('a save that fails is a Failure, not a throw', () async {
    when(() => sidecar.send(any(), any(), any()))
        .thenThrow(const SidecarException(404, 'no such media'));

    expect(
      await repository.saveOffset(
        mediaId: 'm1',
        offset: const Duration(milliseconds: -150),
      ),
      const Left(ServerFailure(status: 404, message: 'no such media')),
    );
  });

  test('the shift is saved in milliseconds', () async {
    when(() => sidecar.send(any(), any(), any()))
        .thenAnswer((_) async => <String, dynamic>{});

    final result = await repository.saveOffset(
      mediaId: 'm1',
      offset: const Duration(milliseconds: -150),
    );

    verify(() => sidecar.send('PUT', '/media/m1/offset', {'offset_ms': -150}))
        .called(1);
    expect(result, const Right(unit));
  });
}
