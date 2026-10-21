import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/settings/domain/entities/media_folder.dart';

/// The folders the library reads videos from.
abstract interface class MediaFolderRepository {
  /// Every folder the library reads, with how many videos each holds.
  Future<Result<List<MediaFolder>>> folders();

  /// Adds [path] to the folders read. Answers every folder that is read
  /// afterwards, so a caller can draw the list without reading it again.
  Future<Result<List<MediaFolder>>> add(String path);

  /// Stops reading [path], leaving the files where they are. Answers the
  /// folders that are left.
  Future<Result<List<MediaFolder>>> remove(String path);
}
