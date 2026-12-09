import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/core/sidecar/wire/media_settings_dto.dart';
import 'package:learnflex/features/library/data/media_library_dto.dart';
import 'package:learnflex/features/library/domain/entities/media_library.dart';
import 'package:learnflex/features/library/domain/repositories/library_repository.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';

/// [LibraryRepository] over the sidecar's HTTP API. Each video's still comes
/// with the library, taken by the sidecar into the app's own cache.
class LibraryApiRepository implements LibraryRepository {
  LibraryApiRepository(this._sidecar);

  final SidecarClient _sidecar;

  @override
  Future<Result<MediaLibrary>> library() => attempt(() async {
    final res = await _sidecar.send('GET', '/library');
    return MediaLibraryDto.fromJson(res).toDomain();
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
