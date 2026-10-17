import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/core/sidecar/wire/media_settings_dto.dart';
import 'package:learnflex/features/library/data/library_folder_dto.dart';
import 'package:learnflex/features/library/data/system_thumbnails.dart';
import 'package:learnflex/features/library/domain/entities/library_folder.dart';
import 'package:learnflex/features/library/domain/repositories/library_repository.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';

/// [LibraryRepository] over the sidecar's HTTP API, with each video's still from
/// the desktop's thumbnail cache.
class LibraryApiRepository implements LibraryRepository {
  LibraryApiRepository(this._sidecar);

  final SidecarClient _sidecar;

  @override
  Future<Result<LibraryFolder?>> folder([String? path]) => attempt(() async {
    final uri = path == null
        ? '/library'
        : '${Uri(path: '/library', queryParameters: {'path': path})}';
    final res = await _sidecar.send('GET', uri);
    return res['path'] == null
        ? null
        : LibraryFolderDto.fromJson(
            res,
            thumbnailOf: systemThumbnail,
          ).toDomain();
  });

  @override
  Future<Result<({ProviderPreset preset, bool remote})>> provider() =>
      attempt(() async {
        final settings = MediaSettingsDto.fromJson(
          await _sidecar.send('GET', '/settings'),
        );
        return (
          preset: ProviderPreset.fromWire(settings.preset),
          remote: settings.remote,
        );
      });
}
