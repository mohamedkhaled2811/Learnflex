import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';
import 'package:learnflex/features/settings/domain/entities/connection_test.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';

/// What a connection test is doing, or what it said.
///
/// The copy is not here: the dialog has a `BuildContext` to read it from, so
/// the state says what happened and the feature's labels say what that reads.
sealed class ProviderTestStatus extends Equatable {
  const ProviderTestStatus();
}

/// A test is in flight. [model] is the model being checked, empty when only the
/// server's list of models is being asked for.
final class ProviderTesting extends ProviderTestStatus {
  const ProviderTesting([this.model = '']);

  final String model;

  @override
  List<Object?> get props => [model];
}

/// The server answered about [model], empty when it was only asked for the
/// model's names.
final class ProviderTested extends ProviderTestStatus {
  const ProviderTested(this.tested, this.model);

  final ConnectionTest tested;
  final String model;

  @override
  List<Object?> get props => [tested, model];
}

/// The request could not be made at all, or the sidecar would not answer it.
final class ProviderTestFailed extends ProviderTestStatus {
  const ProviderTestFailed(this.reason);

  final String reason;

  @override
  List<Object?> get props => [reason];
}

/// The provider settings dialog: what the reader has chosen, what the server
/// offers, and where the last test got to.
class ProviderSettingsState extends Equatable {
  const ProviderSettingsState({
    this.preset = ProviderPreset.ollama,
    this.baseUrl = '',
    this.apiKey = '',
    this.apiKeySet = false,
    this.analysisModel = '',
    this.chatModel = '',
    this.models = const [],
    this.busy = true,
    this.status,
    this.hint,
  });

  final ProviderPreset preset;
  final String baseUrl;

  /// What has been typed in the key field, which starts empty whatever is
  /// stored: the key itself never comes back from the sidecar.
  final String apiKey;

  /// Whether a key is held in the OS keychain.
  final bool apiKeySet;

  final String analysisModel;

  /// Empty when questions are answered with the analysis model.
  final String chatModel;

  /// Whether the base URL points at another machine, which is what the notice
  /// about subtitle text and questions leaving this computer is drawn from. A
  /// URL with space around it is read as what was typed in the middle.
  bool get remote => isRemoteBaseUrl(baseUrl.trim());

  /// The host the base URL names, shown in that notice. Empty when it names
  /// none.
  String get remoteHost => hostOf(baseUrl.trim());

  /// The models the last test listed. Kept while a new one runs, so the
  /// pickers do not empty themselves under the reader's hands.
  final List<String> models;

  /// Whether a request is in flight. The dialog's Test and Save wait on it.
  final bool busy;

  final ProviderTestStatus? status;

  /// What to do about a model the server has not fetched, when it said so.
  final String? hint;

  /// Whether the status line is an error rather than a result.
  bool get failed => switch (status) {
    ProviderTestFailed() => true,
    ProviderTested(tested: final tested) => !tested.ok,
    _ => false,
  };

  ProviderSettingsState copyWith({
    ProviderPreset? preset,
    String? baseUrl,
    String? apiKey,
    bool? apiKeySet,
    String? analysisModel,
    String? chatModel,
    List<String>? models,
    bool? busy,
    Object? status = unset,
    Object? hint = unset,
  }) => ProviderSettingsState(
    preset: preset ?? this.preset,
    baseUrl: baseUrl ?? this.baseUrl,
    apiKey: apiKey ?? this.apiKey,
    apiKeySet: apiKeySet ?? this.apiKeySet,
    analysisModel: analysisModel ?? this.analysisModel,
    chatModel: chatModel ?? this.chatModel,
    models: models ?? this.models,
    busy: busy ?? this.busy,
    status: identical(status, unset)
        ? this.status
        : status as ProviderTestStatus?,
    hint: identical(hint, unset) ? this.hint : hint as String?,
  );

  @override
  List<Object?> get props => [
    preset,
    baseUrl,
    apiKey,
    apiKeySet,
    analysisModel,
    chatModel,
    models,
    busy,
    status,
    hint,
  ];
}
