import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/settings/data/media_folder_dto.dart';
import 'package:learnflex/features/settings/domain/entities/media_folder.dart';
import 'package:learnflex/features/settings/domain/repositories/media_folder_repository.dart';

/// [MediaFolderRepository] over the sidecar's library endpoints, which answer
/// with the folders that are read after every change.
class MediaFolderApiRepository implements MediaFolderRepository {
  MediaFolderApiRepository(this._sidecar);

  final SidecarClient _sidecar;

  @override
  Future<Result<List<MediaFolder>>> folders() =>
      attempt(() async => _folders(await _sidecar.send('GET', '/library')));

  @override
  Future<Result<List<MediaFolder>>> add(String path) => attempt(
    () async => _folders(
      await _sidecar.send('POST', '/library/folders', {'path': path}),
    ),
  );

  @override
  Future<Result<List<MediaFolder>>> remove(String path) => attempt(
    () async => _folders(
      await _sidecar.send(
        'DELETE',
        '${Uri(path: '/library/folders', queryParameters: {'path': path})}',
      ),
    ),
  );

  List<MediaFolder> _folders(Map<String, dynamic> res) => [
    for (final folder in MediaFolderDto.listFromJson(res)) folder.toDomain(),
  ];
}
