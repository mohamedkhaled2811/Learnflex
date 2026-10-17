import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/player/domain/entities/media_probe.dart';
import 'package:learnflex/features/player/domain/entities/media_session.dart';

/// The sidecar's view of a file (SPEC › Sidecar API): opening one, remembering
/// where playback got to, and asking ffprobe about one that will not play.
abstract interface class MediaRepository {
  /// Hashes [path], registers it and answers what the sidecar knows about it.
  Future<Result<MediaSession>> open(String path);

  /// Saves where playback is. [finished] says the file ran to its end, which is
  /// stored as the start rather than as the end, so it plays again from the top.
  Future<Result<Unit>> savePosition(
    String mediaId, {
    required Duration position,
    required bool finished,
  });

  /// ffprobe's view of [path], for the file the engine refused.
  Future<Result<MediaProbe>> probe(String path);
}
