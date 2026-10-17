import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';
import 'package:learnflex/features/settings/presentation/cubit/provider_settings_state.dart';

/// The name a provider is shown under, in the interface's language.
String providerPresetLabel(AppLocalizations l10n, ProviderPreset preset) =>
    switch (preset) {
      ProviderPreset.ollama => l10n.presetOllama,
      ProviderPreset.lmStudio => l10n.presetLmStudio,
      ProviderPreset.openai => l10n.presetOpenAi,
      ProviderPreset.openRouter => l10n.presetOpenRouter,
      ProviderPreset.custom => l10n.presetCustom,
    };

/// What the dialog's one status line says, in the interface's language.
String providerTestStatusLine(
  AppLocalizations l10n,
  ProviderTestStatus? status,
) => switch (status) {
  null => '',
  ProviderTesting(model: final model) =>
    model.isEmpty ? l10n.connecting : l10n.checkingModel(model),
  ProviderTested(tested: final tested, model: final model) =>
    !tested.ok
        ? tested.error ?? ''
        : model.isEmpty
        ? l10n.connectedModels(tested.models.length)
        : l10n.modelWorks(model, tested.mode ?? ''),
  ProviderTestFailed(reason: final reason) => reason,
};
