import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/core/sidecar/wire/media_settings_dto.dart';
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
  Future<Result<String>> load() => attempt(() async {
    final settings = MediaSettingsDto.fromJson(
      await _sidecar.send('GET', '/settings'),
    );
    // The setting can hold a language a newer app wrote, so a value this app
    // cannot draw is a reason to keep the fallback, not to fail.
    return interfaceLanguages.contains(settings.uiLanguage)
        ? settings.uiLanguage
        : defaultLanguage;
  });

  @override
  Future<Result<Unit>> save(String code) => attempt(() async {
    await _sidecar.send('PUT', '/settings', {settingKey: code});
    return unit;
  });
}
