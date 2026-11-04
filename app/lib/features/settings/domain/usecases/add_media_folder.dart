import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/settings/domain/entities/media_folder.dart';
import 'package:learnflex/features/settings/domain/repositories/media_folder_repository.dart';

/// Adds a folder of videos to the library, its subfolders included, and answers
/// the folders the library then reads.
class AddMediaFolder {
  const AddMediaFolder(this._repository);

  final MediaFolderRepository _repository;

  Future<Result<List<MediaFolder>>> call(String path) => _repository.add(path);
}
