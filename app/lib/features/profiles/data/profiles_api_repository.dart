import 'package:learnflex/core/error/failure_mapper.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/profiles/domain/entities/profile.dart';
import 'package:learnflex/features/profiles/domain/repositories/profiles_repository.dart';

/// [ProfilesRepository] over the sidecar's HTTP API.
class ProfilesApiRepository implements ProfilesRepository {
  ProfilesApiRepository(this._sidecar);

  final SidecarClient _sidecar;

  @override
  Future<({List<Profile> all, int activeId})> load() => _mapped(() async {
    final res = await _sidecar.send('GET', '/profiles');
    return (
      all: [
        for (final p in res['profiles'] as List)
          Profile.fromJson(p as Map<String, dynamic>),
      ],
      activeId: res['active_id'] as int,
    );
  });

  @override
  Future<void> activate(int id) => _mapped(() async {
    await _sidecar.send('POST', '/profiles/$id/activate');
  });

  @override
  Future<Profile> create({
    required String name,
    required String targetLang,
    required String nativeLang,
    required String level,
    int knownTopN = 0,
  }) => _mapped(() async {
    final res = await _sidecar.send('POST', '/profiles', {
      'name': name,
      'target_lang': targetLang,
      'native_lang': nativeLang,
      'level': level,
      'known_top_n': knownTopN,
    });
    return Profile.fromJson(res);
  });

  @override
  Future<int> markKnownWords(List<String> words) => _mapped(() async {
    final res = await _sidecar.send('POST', '/profiles/active/known-words', {
      'words': words,
    });
    return res['added'] as int;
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
