import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/settings/domain/entities/media_folder.dart';
import 'package:learnflex/features/settings/domain/repositories/media_folder_repository.dart';

/// Stops the library from reading a folder. The files and the learner's
/// progress in them are left alone.
class RemoveMediaFolder {
  const RemoveMediaFolder(this._repository);

  final MediaFolderRepository _repository;

  Future<Result<List<MediaFolder>>> call(String path) =>
      _repository.remove(path);
}
