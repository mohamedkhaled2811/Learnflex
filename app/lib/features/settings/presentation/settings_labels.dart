import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';

/// The name a provider is shown under, in the interface's language.
String providerPresetLabel(AppLocalizations l10n, ProviderPreset preset) =>
    switch (preset) {
      ProviderPreset.ollama => l10n.presetOllama,
      ProviderPreset.lmStudio => l10n.presetLmStudio,
      ProviderPreset.openai => l10n.presetOpenAi,
      ProviderPreset.openRouter => l10n.presetOpenRouter,
      ProviderPreset.custom => l10n.presetCustom,
    };
