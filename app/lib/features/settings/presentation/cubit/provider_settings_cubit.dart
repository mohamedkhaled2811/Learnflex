import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/state/app_cubit.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';
import 'package:learnflex/features/settings/domain/usecases/load_provider_settings.dart';
import 'package:learnflex/features/settings/domain/usecases/save_provider_settings.dart';
import 'package:learnflex/features/settings/domain/usecases/test_connection.dart';
import 'package:learnflex/features/settings/presentation/cubit/provider_settings_state.dart';

/// Which server the app talks to: reads what is saved, asks a server what it
/// can do, and stores an answer once the models in it are checked.
///
/// One visit to the dialog is one of these, so the state is that visit's and
/// nothing outlives it.
class ProviderSettingsCubit extends AppCubit<ProviderSettingsState> {
  ProviderSettingsCubit(this._load, this._save, this._test)
    : super(const ProviderSettingsState());

  final LoadProviderSettings _load;
  final SaveProviderSettings _save;
  final TestConnection _test;

  /// Reads the stored settings, then lists the server's models so the pickers
  /// are filled by the time the dialog has been read. A load that failed says
  /// so instead: there is no address to ask about.
  Future<void> open() async {
    final result = await _load();
    if (isClosed) return;
    switch (result) {
      case Right(value: final saved):
        emit(
          state.copyWith(
            preset: saved.preset,
            baseUrl: saved.baseUrl,
            analysisModel: saved.analysisModel,
            chatModel: saved.chatModel,
            apiKeySet: saved.apiKeySet,
            busy: false,
          ),
        );
        await testConnection();
      case Left(value: final failure):
        emit(
          state.copyWith(
            busy: false,
            status: ProviderTestFailed(failure.message),
          ),
        );
    }
  }

  /// Picks a provider family. Only a preset with an address of its own fills
  /// the base URL in; a custom one leaves what is there alone. Model names
  /// belong to a server, so both go and the list does too.
  void selectPreset(ProviderPreset preset) {
    final base = preset.baseUrl;
    emit(
      state.copyWith(
        preset: preset,
        baseUrl: base ?? state.baseUrl,
        analysisModel: '',
        chatModel: '',
        models: const [],
        status: null,
        hint: null,
      ),
    );
  }

  /// An address that was typed is a custom server, whatever the chip said.
  void baseUrlChanged(String baseUrl) =>
      emit(state.copyWith(baseUrl: baseUrl, preset: ProviderPreset.custom));

  void apiKeyChanged(String apiKey) => emit(state.copyWith(apiKey: apiKey));

  void analysisModelChanged(String model) =>
      emit(state.copyWith(analysisModel: model));

  void chatModelChanged(String model) => emit(state.copyWith(chatModel: model));

  /// Lists the models at the current base URL, and with [model] named also
  /// checks that it answers in JSON. Answers whether the server could.
  Future<bool> testConnection({String model = ''}) async {
    emit(
      state.copyWith(busy: true, status: ProviderTesting(model), hint: null),
    );
    final result = await _test(
      baseUrl: state.baseUrl,
      apiKey: state.apiKey,
      model: model,
    );
    if (isClosed) return false;
    switch (result) {
      case Right(value: final tested):
        emit(
          state.copyWith(
            busy: false,
            models: tested.models,
            hint: tested.hint,
            status: ProviderTested(tested, model),
          ),
        );
        return tested.ok;
      case Left(value: final failure):
        emit(
          state.copyWith(
            busy: false,
            status: ProviderTestFailed(failure.message),
          ),
        );
        return false;
    }
  }

  /// Stores what is on screen, then checks each model that was chosen for it.
  /// Answers whether every chosen model works: a model that does not leaves
  /// the dialog open with the reason, and the settings are already stored.
  Future<bool> save() async {
    final stored = await _save(
      ProviderSettings(
        preset: state.preset,
        baseUrl: state.baseUrl,
        analysisModel: state.analysisModel,
        chatModel: state.chatModel,
        apiKeySet: state.apiKeySet,
      ),
      apiKey: state.apiKey,
    );
    if (isClosed) return false;
    switch (stored) {
      case Right(value: final saved):
        emit(state.copyWith(apiKeySet: saved.apiKeySet, apiKey: ''));
      case Left(value: final failure):
        emit(
          state.copyWith(
            busy: false,
            status: ProviderTestFailed(failure.message),
          ),
        );
        return false;
    }
    // Check each chosen model once, which also stores the JSON mode it works
    // in for next time.
    for (final model in {state.analysisModel, state.chatModel}) {
      if (model.isEmpty) continue;
      if (!await testConnection(model: model)) return false;
    }
    return true;
  }
}
