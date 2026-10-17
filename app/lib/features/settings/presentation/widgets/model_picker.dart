import 'package:flutter/material.dart';
import 'package:learnflex/core/strings/l10n.dart';

/// The models a server offers.
///
/// A model that is already chosen stays in the list even when the server has
/// not been reached yet, so a saved choice is not missing on open. With an
/// [emptyLabel] the list starts with an entry standing for "no model of its
/// own", which is how the chat model says it answers with the analysis one.
class ModelPicker extends StatelessWidget {
  const ModelPicker({
    super.key,
    required this.label,
    required this.value,
    required this.models,
    required this.onChanged,
    this.emptyLabel,
  });

  final String label;
  final String value;
  final List<String> models;
  final ValueChanged<String> onChanged;
  final String? emptyLabel;

  @override
  Widget build(BuildContext context) {
    final options = {
      if (emptyLabel != null) '',
      ...models,
      if (value.isNotEmpty) value,
    };
    return DropdownButtonFormField<String>(
      initialValue: options.contains(value) ? value : null,
      // The field is not wide enough for a model name at the size Material
      // draws an unfocused hint, so the row takes the width it is given and
      // ellipsises rather than overflowing the panel.
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      hint: Text(
        models.isEmpty ? context.l10n.toChooseModel : context.l10n.chooseAModel,
      ),
      items: [
        for (final m in options)
          DropdownMenuItem(value: m, child: Text(m.isEmpty ? emptyLabel! : m)),
      ],
      onChanged: (m) => onChanged(m ?? ''),
    );
  }
}
