import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/strings/languages_manager.dart';
import 'package:learnflex/features/settings/presentation/cubit/interface_language_cubit.dart';
import 'package:learnflex/features/settings/presentation/cubit/interface_language_state.dart';

/// The chips that switch the interface's language. Each names a language in
/// that language, so a reader who cannot read the current one can still find
/// their own.
class InterfaceLanguagePicker extends StatelessWidget {
  const InterfaceLanguagePicker({super.key});

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<InterfaceLanguageCubit, InterfaceLanguageState>(
        builder: (context, state) => Wrap(
          spacing: AppScale.s8,
          runSpacing: AppScale.s8,
          children: [
            for (final code in interfaceLanguages)
              ChoiceChip(
                label: Text(Languages.name(code)),
                selected: state.language == code,
                onSelected: (_) =>
                    context.read<InterfaceLanguageCubit>().switchTo(code),
              ),
          ],
        ),
      );
}
