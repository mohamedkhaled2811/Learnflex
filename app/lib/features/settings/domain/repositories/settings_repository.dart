import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/settings/domain/entities/connection_test.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';

/// Which server the app talks to: what is saved, what is written back, and
/// whether that server answers.
abstract interface class SettingsRepository {
  /// The stored settings, with the spec's defaults for anything never saved.
  Future<Result<ProviderSettings>> load();

  /// Stores [settings] and answers what the sidecar then holds. [apiKey] is
  /// absent or empty when the key is not being changed, because an empty key
  /// would clear the one in the keychain.
  Future<Result<ProviderSettings>> save(
    ProviderSettings settings, {
    String? apiKey,
  });

  /// Lists the models at [baseUrl]. With [model] named, also checks that model
  /// answers in JSON. A server that refused to answer comes back as a
  /// [ConnectionTest] with `ok: false`, not as a failure: the dialog shows the
  /// reason and stays open.
  Future<Result<ConnectionTest>> test({
    required String baseUrl,
    String? apiKey,
    String? model,
  });
}
