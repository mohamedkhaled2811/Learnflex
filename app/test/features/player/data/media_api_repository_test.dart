import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/error/sidecar_exception.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/player/data/media_api_repository.dart';
import 'package:learnflex/features/player/domain/entities/media_probe.dart';
import 'package:learnflex/features/player/domain/entities/media_session.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:mocktail/mocktail.dart';

class FakeSidecar extends Mock implements SidecarClient {}

void main() {
  late FakeSidecar sidecar;
  late MediaApiRepository media;

  setUp(() {
    sidecar = FakeSidecar();
    media = MediaApiRepository(sidecar);
  });

  test('opening a file is the session the sidecar answers with', () async {
    when(() => sidecar.send(any(), any(), any())).thenAnswer(
      (_) async => {
        'media_id': 'm1',
        'last_position_ms': 42000,
        'subtitle_offset_ms': -250,
        'rotate': 90,
        'subtitle_sources': [
          {
            'kind': 'external',
            'locator': '/films/one.en.srt',
            'lang': 'en',
            'codec': 'srt',
            'title': 'one.en.srt',
            'image': false,
          },
        ],
      },
    );

    final result = await media.open('/films/one.mkv');

    final session = (result as Right<Failure, MediaSession>).value;
    expect(session.mediaId, 'm1');
    expect(session.savedPosition, const Duration(seconds: 42));
    expect(session.subtitleOffset, const Duration(milliseconds: -250));
    expect(session.rotate, 90);
    expect(
      session.sources.single,
      const SubtitleSource(
        kind: SubtitleSourceKind.external,
        locator: '/films/one.en.srt',
        lang: 'en',
        codec: 'srt',
        title: 'one.en.srt',
      ),
    );
  });

  test('the open carries the path, and nothing else', () async {
    when(() => sidecar.send(any(), any(), any()))
        .thenAnswer((_) async => {'media_id': 'm1'});

    await media.open('/films/one.mkv');

    verify(
      () => sidecar.send('POST', '/media/open', {'path': '/films/one.mkv'}),
    ).called(1);
  });

  test('a file opened for the first time has nothing to resume', () async {
    when(() => sidecar.send(any(), any(), any()))
        .thenAnswer((_) async => {'media_id': 'm1', 'last_position_ms': 3000});

    final result = await media.open('/films/one.mkv');

    final session = (result as Right<Failure, MediaSession>).value;
    expect(session.resumable, isFalse);
    expect(session.subtitleOffset, Duration.zero);
    expect(session.rotate, 0);
  });

  test('a save carries the position and whether the file finished', () async {
    when(() => sidecar.send(any(), any(), any()))
        .thenAnswer((_) async => <String, dynamic>{});

    final result = await media.savePosition(
      'm1',
      position: const Duration(minutes: 12),
      finished: true,
    );

    expect(result, const Right<Failure, Unit>(unit));
    verify(
      () => sidecar.send('PUT', '/media/m1/position', {
        'position_ms': 720000,
        'finished': true,
      }),
    ).called(1);
  });

  test(
    'a probe that cannot be made is a failure, not an empty probe',
    () async {
      when(() => sidecar.send('POST', '/media/probe', any()))
          .thenThrow(const SidecarException(503, 'the sidecar is not ready'));

      final result = await media.probe('/films/one.mkv');

      expect(
        result,
        const Left<Failure, MediaProbe>(
          ServerFailure(status: 503, message: 'the sidecar is not ready'),
        ),
      );
    },
  );

  test(
    'a probe is the container, its streams and ffprobe’s own words',
    () async {
      when(() => sidecar.send(any(), any(), any())).thenAnswer(
        (_) async => {
          'container': 'Matroska / WebM',
          'error': 'moov atom not found',
          'streams': [
            {'index': 0, 'type': 'video', 'codec': 'hevc', 'width': 3840},
          ],
        },
      );

      final result = await media.probe('/films/one.mkv');

      final probe = (result as Right<Failure, MediaProbe>).value;
      expect(probe.container, 'Matroska / WebM');
      expect(probe.error, 'moov atom not found');
      expect(probe.streams.single.width, 3840);
    },
  );
}
