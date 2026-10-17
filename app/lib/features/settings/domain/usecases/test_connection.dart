import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/settings/domain/entities/connection_test.dart';
import 'package:learnflex/features/settings/domain/repositories/settings_repository.dart';

/// Asks a server what it can do: which models it has, or whether one named
/// model answers in JSON.
class TestConnection {
  const TestConnection(this._repository);

  final SettingsRepository _repository;

  /// Without [model], only the model's names are asked for.
  Future<Result<ConnectionTest>> call({
    required String baseUrl,
    String? apiKey,
    String? model,
  }) => _repository.test(baseUrl: baseUrl, apiKey: apiKey, model: model);
}
