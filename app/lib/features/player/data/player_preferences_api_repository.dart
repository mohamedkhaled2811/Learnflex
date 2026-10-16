import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/core/sidecar/wire/media_settings_dto.dart';
import 'package:learnflex/features/player/domain/entities/player_preferences.dart';
import 'package:learnflex/features/player/domain/repositories/player_preferences_repository.dart';

/// [PlayerPreferencesRepository] over the sidecar's settings store.
///
/// The player's two settings share `GET /settings` with the interface language
/// and the language model, which is why this reads the one DTO all of them read
/// and keeps its own two fields.
class PlayerPreferencesApiRepository implements PlayerPreferencesRepository {
  PlayerPreferencesApiRepository(this._sidecar);

  final SidecarClient _sidecar;

  @override
  Future<Result<PlayerPreferences>> load() => attempt(() async {
    final settings = MediaSettingsDto.fromJson(
      await _sidecar.send('GET', '/settings'),
    );
    return PlayerPreferences(
      pauseOnUnknown: settings.pauseOnUnknown,
      whisperModel: settings.whisperModel,
    );
  });

  @override
  Future<Result<Unit>> save({bool? pauseOnUnknown, String? whisperModel}) =>
      attempt(() async {
        // Only what was given: the store merges, so a field left out keeps the
        // value it had, and one toggle does not have to know about the other.
        await _sidecar.send('PUT', '/settings', {
          'pause_on_unknown': ?pauseOnUnknown,
          'whisper_model': ?whisperModel,
        });
        return unit;
      });
}
