import 'package:learnflex/core/error/failure_mapper.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/settings/domain/repositories/interface_language_repository.dart';

/// [InterfaceLanguageRepository] over the sidecar's settings, where the choice
/// sits beside the player's own settings.
class InterfaceLanguageApiRepository implements InterfaceLanguageRepository {
  InterfaceLanguageApiRepository(this._sidecar);

  /// The settings key the choice is stored under.
  static const settingKey = 'ui_language';

  final SidecarClient _sidecar;

  @override
  Future<String> load() => _mapped(() async {
    final saved = (await _sidecar.send('GET', '/settings'))[settingKey];
    return saved is String && interfaceLanguages.contains(saved)
        ? saved
        : defaultLanguage;
  });

  @override
  Future<void> save(String code) => _mapped(() async {
    await _sidecar.send('PUT', '/settings', {settingKey: code});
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
