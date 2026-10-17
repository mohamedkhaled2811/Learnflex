import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';
import 'package:learnflex/features/settings/domain/repositories/settings_repository.dart';

/// Reads the stored provider settings, for the dialog to open on.
class LoadProviderSettings {
  const LoadProviderSettings(this._repository);

  final SettingsRepository _repository;

  Future<Result<ProviderSettings>> call() => _repository.load();
}
