import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/repositories/subtitle_repository.dart';

/// [SubtitleRepository] over the sidecar's HTTP API.
///
/// Every load goes to `POST /subtitles/load`: a subtitle file the learner
/// picked is an ordinary external source, not an endpoint of its own. Nothing is
/// cached here — a repeat load asks the sidecar again, which reads its stored
/// rows back and answers the same `source_id`.
class SubtitlesApiRepository implements SubtitleRepository {
  SubtitlesApiRepository(this._sidecar);

  final SidecarClient _sidecar;

  @override
  List<SubtitleSource> sourcesFromOpenMedia(Map<String, dynamic> media) => [
    for (final j in media['subtitle_sources'] as List? ?? const [])
      SubtitleSource.fromJson(j as Map<String, dynamic>),
  ];

  @override
  Future<Result<LoadedCues>> loadCues({
    required String mediaId,
    required SubtitleSource source,
  }) => attempt(
    () => _sidecar
        .send('POST', '/subtitles/load', {
          'media_id': mediaId,
          'kind': source.kind.wire,
          'locator': source.locator,
          'codec': source.codec,
          'lang': source.lang,
        })
        .then(LoadedCues.fromJson),
  );

  @override
  Future<Result<LoadedCues>> loadExternalSubtitleFile({
    required String mediaId,
    required String absolutePath,
    required String codec,
    required String title,
  }) => attempt(
    () => _sidecar
        .send('POST', '/subtitles/load', {
          'media_id': mediaId,
          'kind': SubtitleSourceKind.external.wire,
          'locator': absolutePath,
          'codec': codec,
          'lang': null,
        })
        .then(LoadedCues.fromJson),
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
