import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';
import 'package:learnflex/features/settings/domain/repositories/settings_repository.dart';

/// Stores the provider settings, and answers what the sidecar then holds.
///
/// [apiKey] is null or empty when the key is not being changed: an empty key
/// would clear the one in the keychain, and the key itself never comes back
/// from the sidecar.
class SaveProviderSettings {
  const SaveProviderSettings(this._repository);

  final SettingsRepository _repository;

  Future<Result<ProviderSettings>> call(
    ProviderSettings settings, {
    String? apiKey,
  }) => _repository.save(settings, apiKey: apiKey);
}
