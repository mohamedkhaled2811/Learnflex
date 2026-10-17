import 'package:flutter/material.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';
import 'package:learnflex/features/settings/presentation/settings_labels.dart';

/// The provider families to pick from. Each fills in an address and nothing
/// else; what that address serves is chosen after it has been tested.
class PresetChips extends StatelessWidget {
  const PresetChips({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final ProviderPreset selected;
  final ValueChanged<ProviderPreset> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppScale.s8,
    runSpacing: AppScale.s8,
    children: [
      for (final p in ProviderPreset.values)
        ChoiceChip(
          label: Text(providerPresetLabel(context.l10n, p)),
          selected: selected == p,
          onSelected: (_) => onSelected(p),
        ),
    ],
  );
}
