import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/core/sidecar/wire/media_settings_dto.dart';
import 'package:learnflex/features/settings/data/connection_test_dto.dart';
import 'package:learnflex/features/settings/domain/entities/connection_test.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';
import 'package:learnflex/features/settings/domain/repositories/settings_repository.dart';

/// [SettingsRepository] over the sidecar's HTTP API.
class ProviderSettingsApiRepository implements SettingsRepository {
  ProviderSettingsApiRepository(this._sidecar);

  final SidecarClient _sidecar;

  @override
  Future<Result<ProviderSettings>> load() => attempt(() async {
    final settings = MediaSettingsDto.fromJson(
      await _sidecar.send('GET', '/settings'),
    );
    return _toDomain(settings);
  });

  @override
  Future<Result<ProviderSettings>> save(
    ProviderSettings settings, {
    String? apiKey,
  }) => attempt(() async {
    // The sidecar answers with the whole stored view, so the caller learns what
    // it now holds rather than what it asked for.
    final saved = MediaSettingsDto.fromJson(
      await _sidecar.send('PUT', '/settings', {
        'preset': settings.preset.wireName,
        'base_url': settings.baseUrl.trim(),
        'analysis_model': settings.analysisModel,
        'chat_model': settings.chatModel,
        // An empty key deletes the one in the keychain, and the field the
        // sidecar stores is per base URL, so an untouched key sends no field.
        if (apiKey != null && apiKey.isNotEmpty) 'api_key': apiKey,
      }),
    );
    return _toDomain(saved);
  });

  @override
  Future<Result<ConnectionTest>> test({
    required String baseUrl,
    String? apiKey,
    String? model,
  }) => attempt(
    () async => ConnectionTestDto.fromJson(
      await _sidecar.send('POST', '/llm/test', {
        'base_url': baseUrl.trim(),
        if (apiKey != null && apiKey.isNotEmpty) 'api_key': apiKey,
        // Always sent: an empty model is how the sidecar is told the answer is
        // only the list of models.
        'model': model ?? '',
      }),
    ).toDomain(),
  );

  /// A key is never read: the sidecar does not send one, only [MediaSettingsDto
  /// .apiKeySet] saying whether the keychain holds one.
  ProviderSettings _toDomain(MediaSettingsDto s) => ProviderSettings(
    preset: ProviderPreset.fromWire(s.preset),
    baseUrl: s.baseUrl,
    analysisModel: s.analysisModel,
    chatModel: s.chatModel,
    apiKeySet: s.apiKeySet,
  );
}
