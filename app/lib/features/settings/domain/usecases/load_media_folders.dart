import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/settings/domain/entities/media_folder.dart';
import 'package:learnflex/features/settings/domain/repositories/media_folder_repository.dart';

/// Reads the folders the library reads videos from.
class LoadMediaFolders {
  const LoadMediaFolders(this._repository);

  final MediaFolderRepository _repository;

  Future<Result<List<MediaFolder>>> call() => _repository.folders();
}
