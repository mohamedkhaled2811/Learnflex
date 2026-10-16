import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/player/domain/entities/player_preferences.dart';

/// The player's own settings, as the sidecar stores them beside the interface
/// language.
abstract interface class PlayerPreferencesRepository {
  Future<Result<PlayerPreferences>> load();

  /// Saves the fields that are given and leaves the rest as they are, so one
  /// toggle does not have to know about the other.
  Future<Result<Unit>> save({
    bool? pauseOnUnknown,
    String? whisperModel,
  });
}
