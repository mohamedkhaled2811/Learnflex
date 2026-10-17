import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/di/injection.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';
import 'package:learnflex/features/settings/domain/usecases/load_provider_settings.dart';
import 'package:learnflex/features/settings/domain/usecases/save_provider_settings.dart';
import 'package:learnflex/features/settings/domain/usecases/test_connection.dart';
import 'package:learnflex/features/settings/presentation/cubit/provider_settings_cubit.dart';
import 'package:learnflex/features/settings/presentation/cubit/provider_settings_state.dart';
import 'package:learnflex/features/settings/presentation/settings_labels.dart';
import 'package:learnflex/features/settings/presentation/widgets/interface_language_picker.dart';

/// Which server the app talks to: the interface's own language above it, then
/// the provider, its key, and the two models.
class ProviderSettingsDialog extends StatefulWidget {
  const ProviderSettingsDialog({super.key});

  @override
  State<ProviderSettingsDialog> createState() => _ProviderSettingsDialogState();
}

class _ProviderSettingsDialogState extends State<ProviderSettingsDialog> {
  /// The two text fields are the dialog's own: a `TextFormField` reads its
  /// value once, and the base URL arrives after the load answers.
  late final TextEditingController baseUrl = TextEditingController();
  final apiKey = TextEditingController();

  @override
  void dispose() {
    baseUrl.dispose();
    apiKey.dispose();
    super.dispose();
  }

  /// Writes the base URL into its field when the cubit changed it, which is the
  /// load landing and a preset chip; what was typed is already in there.
  void _follow(ProviderSettingsState state) {
    if (state.baseUrl != baseUrl.text) baseUrl.text = state.baseUrl;
  }

  Future<void> _save() async {
    final saved = await context.read<ProviderSettingsCubit>().save();
    if (saved && mounted) Navigator.pop(context);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocConsumer<ProviderSettingsCubit, ProviderSettingsState>(
    listenWhen: (previous, current) => previous.baseUrl != current.baseUrl,
    listener: (context, state) => _follow(state),
    builder: (context, state) {
      final cubit = context.read<ProviderSettingsCubit>();
      final remote = isRemoteBaseUrl(state.baseUrl);
      final status = providerTestStatusLine(context.l10n, state.status);
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSize.dialogMaxWidth),
        child: GlassPanel(
          padding: const EdgeInsets.all(AppScale.s24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The interface's own language, apart from the model below it
                // and apart from the languages a profile learns. Each chip
                // names a language in that language.
                Text(
                  context.l10n.interfaceLanguage,
                  style: AppTextStyles.semiBold(size: AppFontSize.s22),
                ),
                const SizedBox(height: AppScale.s12),
                const InterfaceLanguagePicker(),
                const Divider(height: AppScale.s32),
                Text(
                  context.l10n.languageModel,
                  style: AppTextStyles.semiBold(size: AppFontSize.s22),
                ),
                const SizedBox(height: AppScale.s16),
                Wrap(
                  spacing: AppScale.s8,
                  runSpacing: AppScale.s8,
                  children: [
                    for (final p in ProviderPreset.values)
                      ChoiceChip(
                        label: Text(providerPresetLabel(context.l10n, p)),
                        selected: state.preset == p,
                        onSelected: (_) => cubit.selectPreset(p),
                      ),
                  ],
                ),
                const SizedBox(height: AppScale.s12),
                TextField(
                  controller: baseUrl,
                  decoration: InputDecoration(labelText: context.l10n.baseUrl),
                  onChanged: cubit.baseUrlChanged,
                ),
                TextField(
                  controller: apiKey,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: context.l10n.apiKey,
                    hintText: state.apiKeySet
                        ? context.l10n.savedInKeychain
                        : (remote ? '' : context.l10n.notNeededLocally),
                  ),
                  onChanged: cubit.apiKeyChanged,
                ),
                const SizedBox(height: AppScale.s12),
                _modelPicker(
                  context,
                  label: context.l10n.analysisModel,
                  value: state.analysisModel,
                  models: state.models,
                  onChanged: cubit.analysisModelChanged,
                ),
                _modelPicker(
                  context,
                  label: context.l10n.chatModel,
                  value: state.chatModel,
                  models: state.models,
                  emptyLabel: context.l10n.sameAsAnalysis,
                  onChanged: cubit.chatModelChanged,
                ),
                if (remote) ...[
                  const SizedBox(height: AppScale.s16),
                  Container(
                    padding: const EdgeInsets.all(AppScale.s12),
                    decoration: BoxDecoration(
                      color: ColorManager.expression.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(AppRadii.notice),
                    ),
                    child: Text(
                      context.l10n.privacyNotice(hostOf(state.baseUrl)),
                    ),
                  ),
                ],
                if (status.isNotEmpty) ...[
                  const SizedBox(height: AppScale.s16),
                  Text(
                    status,
                    style: state.failed
                        ? AppTextStyles.error
                        : AppTextStyles.muted,
                  ),
                ],
                if (state.hint case final String hint)
                  Row(
                    children: [
                      Expanded(
                        child: SelectableText(hint, style: AppTextStyles.mono),
                      ),
                      CtlButton(
                        label: context.l10n.copy,
                        onPressed: () =>
                            Clipboard.setData(ClipboardData(text: hint)),
                        child: const Icon(AppIcons.copy, size: AppScale.s18),
                      ),
                    ],
                  ),
                const SizedBox(height: AppScale.s20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: state.busy
                          ? null
                          : () => cubit.testConnection(),
                      child: Text(context.l10n.testConnection),
                    ),
                    const SizedBox(width: AppScale.s8),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(context.l10n.cancel),
                    ),
                    const SizedBox(width: AppScale.s8),
                    FilledButton(
                      onPressed: state.busy ? null : _save,
                      child: Text(context.l10n.save),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  /// The models a server offers. A saved model stays in the list before the
  /// server can be reached, so a chosen model is not missing on open.
  Widget _modelPicker(
    BuildContext context, {
    required String label,
    required String value,
    required List<String> models,
    required ValueChanged<String> onChanged,
    String? emptyLabel,
  }) {
    final options = {
      if (emptyLabel != null) '',
      ...models,
      if (value.isNotEmpty) value,
    };
    return DropdownButtonFormField<String>(
      initialValue: options.contains(value) ? value : null,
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

/// Shows the dialog over a cubit of its own. The caller pauses playback first.
Future<void> showProviderSettingsDialog(BuildContext context) => showDialog(
  context: context,
  barrierColor: ColorManager.scrimBarrier,
  builder: (_) => Dialog(
    backgroundColor: ColorManager.transparent,
    child: BlocProvider(
      create: (_) => ProviderSettingsCubit(
        sl<LoadProviderSettings>(),
        sl<SaveProviderSettings>(),
        sl<TestConnection>(),
      )..open(),
      child: const ProviderSettingsDialog(),
    ),
  ),
);
