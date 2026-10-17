import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/sidecar/wire/media_settings_dto.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/settings/data/connection_test_dto.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';
import 'package:learnflex/features/settings/presentation/settings_labels.dart';
import 'package:learnflex/features/settings/presentation/widgets/interface_language_picker.dart';

import 'core/sidecar/sidecar_client.dart';

Future<void> showProviderSettings(
  BuildContext context,
  SidecarClient sidecar,
) => showDialog(
  context: context,
  barrierColor: ColorManager.scrimBarrier,
  builder: (_) => Dialog(
    backgroundColor: ColorManager.transparent,
    child: ProviderSettings(sidecar: sidecar),
  ),
);

class ProviderSettings extends StatefulWidget {
  const ProviderSettings({super.key, required this.sidecar});

  final SidecarClient sidecar;

  @override
  State<ProviderSettings> createState() => _ProviderSettingsState();
}

class _ProviderSettingsState extends State<ProviderSettings> {
  final url = TextEditingController();
  final key = TextEditingController();
  ProviderPreset preset = ProviderPreset.ollama;
  String analysisModel = '';
  String chatModel = ''; // '' = same as analysis
  bool keySet = false;
  List<String> models = [];
  bool busy = true;
  String? status; // result of the last test or save
  String? hint; // e.g. an `ollama pull` command
  bool failed = false;

  @override
  void initState() {
    super.initState();
    url.addListener(
      () => setState(() {}),
    ); // the remote notice follows the URL as you type
    widget.sidecar
        .send('GET', '/settings')
        .then(MediaSettingsDto.fromJson)
        .then((s) {
          if (!mounted) return;
          setState(() {
            preset = ProviderPreset.fromWire(s.preset);
            url.text = s.baseUrl;
            analysisModel = s.analysisModel;
            chatModel = s.chatModel;
            keySet = s.apiKeySet;
            busy = false;
          });
          test(); // fill the model lists
        });
  }

  @override
  void dispose() {
    url.dispose();
    key.dispose();
    super.dispose();
  }

  /// Lists the server's models; with [model], also checks it answers in JSON.
  Future<bool> test({String model = ''}) async {
    setState(() {
      busy = true;
      status = model.isEmpty
          ? context.l10n.connecting
          : context.l10n.checkingModel(model);
      hint = null;
    });
    final result = ConnectionTestDto.fromJson(
      await widget.sidecar.send('POST', '/llm/test', {
        'base_url': url.text.trim(),
        if (key.text.isNotEmpty) 'api_key': key.text,
        'model': model,
      }),
    );
    if (!mounted) return false;
    setState(() {
      busy = false;
      failed = !result.ok;
      models = result.models;
      hint = result.hint;
      status = !result.ok
          ? result.error ?? ''
          : model.isEmpty
          ? context.l10n.connectedModels(models.length)
          : context.l10n.modelWorks(model, result.mode ?? '');
    });
    return result.ok;
  }

  Future<void> save() async {
    await widget.sidecar.send('PUT', '/settings', {
      'preset': preset.wireName,
      'base_url': url.text.trim(),
      'analysis_model': analysisModel,
      'chat_model': chatModel,
      if (key.text.isNotEmpty) 'api_key': key.text,
    });
    // Test each chosen model once, which also stores the JSON mode it supports.
    for (final m in {analysisModel, chatModel}.where((m) => m.isNotEmpty)) {
      if (!await test(model: m)) return; // stay open and show why
    }
    if (mounted) Navigator.pop(context);
  }

  DropdownButtonFormField<String> _modelPicker(
    String label,
    String value,
    ValueChanged<String> onChanged, {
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
      onChanged: (m) => setState(() => onChanged(m ?? '')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final remote = isRemoteBaseUrl(url.text.trim());
    final host = hostOf(url.text.trim());
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSize.dialogMaxWidth),
      child: GlassPanel(
        padding: const EdgeInsets.all(AppScale.s24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The interface's own language, apart from the model below it and
              // apart from the languages a profile learns. Each chip names a
              // language in that language.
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
                      selected: preset == p,
                      onSelected: (_) => setState(() {
                        preset = p;
                        final base = p.baseUrl;
                        if (base != null) url.text = base;
                        // Model names belong to a server; pick again after testing the new one.
                        analysisModel = chatModel = '';
                        models = [];
                        status = null;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: AppScale.s12),
              TextField(
                controller: url,
                decoration: InputDecoration(labelText: context.l10n.baseUrl),
                onChanged: (_) => preset = ProviderPreset.custom,
              ),
              TextField(
                controller: key,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: context.l10n.apiKey,
                  hintText: keySet
                      ? context.l10n.savedInKeychain
                      : (remote ? '' : context.l10n.notNeededLocally),
                ),
              ),
              const SizedBox(height: AppScale.s12),
              _modelPicker(
                context.l10n.analysisModel,
                analysisModel,
                (m) => analysisModel = m,
              ),
              _modelPicker(
                context.l10n.chatModel,
                chatModel,
                (m) => chatModel = m,
                emptyLabel: context.l10n.sameAsAnalysis,
              ),
              if (remote) ...[
                const SizedBox(height: AppScale.s16),
                Container(
                  padding: const EdgeInsets.all(AppScale.s12),
                  decoration: BoxDecoration(
                    color: ColorManager.expression.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(AppRadii.notice),
                  ),
                  child: Text(context.l10n.privacyNotice(host)),
                ),
              ],
              if (status != null) ...[
                const SizedBox(height: AppScale.s16),
                Text(
                  status!,
                  style: failed ? AppTextStyles.error : AppTextStyles.muted,
                ),
              ],
              if (hint != null)
                Row(
                  children: [
                    Expanded(
                      child: SelectableText(hint!, style: AppTextStyles.mono),
                    ),
                    CtlButton(
                      label: context.l10n.copy,
                      onPressed: () =>
                          Clipboard.setData(ClipboardData(text: hint!)),
                      child: const Icon(AppIcons.copy, size: AppScale.s18),
                    ),
                  ],
                ),
              const SizedBox(height: AppScale.s20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: busy ? null : () => test(),
                    child: Text(context.l10n.testConnection),
                  ),
                  const SizedBox(width: AppScale.s8),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(context.l10n.cancel),
                  ),
                  const SizedBox(width: AppScale.s8),
                  FilledButton(
                    onPressed: busy ? null : save,
                    child: Text(context.l10n.save),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
