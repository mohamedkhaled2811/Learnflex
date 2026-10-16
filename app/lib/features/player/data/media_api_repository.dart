import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/player/data/media_probe_dto.dart';
import 'package:learnflex/features/player/domain/entities/media_probe.dart';
import 'package:learnflex/features/player/domain/entities/media_session.dart';
import 'package:learnflex/features/player/domain/repositories/media_repository.dart';
import 'package:learnflex/features/subtitles/data/media_open_dto.dart';

/// [MediaRepository] over the sidecar's HTTP API.
class MediaApiRepository implements MediaRepository {
  MediaApiRepository(this._sidecar);

  final SidecarClient _sidecar;

  @override
  Future<Result<MediaSession>> open(String path) => attempt(() async {
    // The answer's track list is the subtitles feature's shape, so it is read
    // by the DTO that already knows it rather than parsed a second time here.
    final media = MediaOpenDto.fromJson(
      await _sidecar.send('POST', '/media/open', {'path': path}),
    );
    return MediaSession(
      mediaId: media.mediaId,
      savedPosition: media.lastPosition,
      subtitleOffset: media.subtitleOffset,
      rotate: media.rotate,
      sources: media.subtitleSources,
    );
  });

  @override
  Future<Result<Unit>> savePosition(
    String mediaId, {
    required Duration position,
    required bool finished,
  }) => attempt(() async {
    await _sidecar.send('PUT', '/media/$mediaId/position', {
      'position_ms': position.inMilliseconds,
      'finished': finished,
    });
    return unit;
  });

  @override
  Future<Result<MediaProbe>> probe(String path) => attempt(
    () async => MediaProbeDto.fromJson(
      await _sidecar.send('POST', '/media/probe', {'path': path}),
    ).toDomain(),
  );
}
