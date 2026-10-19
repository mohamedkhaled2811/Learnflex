import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/subtitles/data/subtitle_dto.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_load_update.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/repositories/subtitle_repository.dart';

class SubtitlesApiRepository implements SubtitleRepository {
  SubtitlesApiRepository(this._sidecar);

  static const _pollInterval = Duration(milliseconds: 400);

  final SidecarClient _sidecar;

  @override
  Stream<Result<SubtitleLoadUpdate>> watchCues({
    required String mediaId,
    required SubtitleSource source,
  }) async* {
    var since = 0;
    while (true) {
      final result = await _loadCues(
        mediaId: mediaId,
        source: source,
        since: since,
      );
      yield result;
      switch (result) {
        case Left():
          return;
        case Right(value: final update):
          since += update.cues.length;
          if (update.isComplete) return;
      }
      await Future<void>.delayed(_pollInterval);
    }
  }

  Future<Result<SubtitleLoadUpdate>> _loadCues({
    required String mediaId,
    required SubtitleSource source,
    required int since,
  }) => attempt(
    () => _sidecar
        .send('POST', '/subtitles/load', {
          'media_id': mediaId,
          'kind': source.kind.wire,
          'locator': source.locator,
          'codec': source.codec,
          'lang': source.lang,
          'since': since,
        })
        .then((json) => SubtitleLoadUpdateDto.fromJson(json).toDomain()),
  );

  @override
  Future<Result<Unit>> saveOffset({
    required String mediaId,
    required Duration offset,
  }) => attempt(() async {
    await _sidecar.send('PUT', '/media/$mediaId/offset', {
      'offset_ms': offset.inMilliseconds,
    });
    return unit;
  });
}
