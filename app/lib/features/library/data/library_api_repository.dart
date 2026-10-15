import 'package:learnflex/core/error/failure_mapper.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/library/data/system_thumbnails.dart';
import 'package:learnflex/features/library/domain/entities/library_folder.dart';
import 'package:learnflex/features/library/domain/repositories/library_repository.dart';

/// [LibraryRepository] over the sidecar's HTTP API, with each video's still from
/// the desktop's thumbnail cache.
class LibraryApiRepository implements LibraryRepository {
  LibraryApiRepository(this._sidecar);

  final SidecarClient _sidecar;

  @override
  Future<LibraryFolder?> folder([String? path]) => _mapped(() async {
    final uri = path == null
        ? '/library'
        : '${Uri(path: '/library', queryParameters: {'path': path})}';
    final res = await _sidecar.send('GET', uri);
    return res['path'] == null
        ? null
        : LibraryFolder.fromJson(res, thumbnailOf: systemThumbnail);
  });

  @override
  Future<({String preset, bool remote})> provider() => _mapped(() async {
    final res = await _sidecar.send('GET', '/settings');
    return (preset: res['preset'] as String, remote: res['remote'] as bool);
  });

  /// Runs [request], mapping a transport error to its `Failure` and rethrowing
  /// anything else unchanged.
  Future<T> _mapped<T>(Future<T> Function() request) async {
    try {
      return await request();
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(toFailure(error) ?? error, stackTrace);
    }
  }
}
