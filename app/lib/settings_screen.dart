import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/typography_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/widgets/glass.dart';

import 'core/sidecar/sidecar_client.dart';

/// A preset only fills in the base URL (SPEC › LLM provider layer).
const presets = {
  'ollama': ('Ollama', 'http://localhost:11434/v1'),
  'lmstudio': ('LM Studio', 'http://localhost:1234/v1'),
  'openai': ('OpenAI', 'https://api.openai.com/v1'),
  'openrouter': ('OpenRouter', 'https://openrouter.ai/api/v1'),
  'custom': ('Custom', null),
};

/// Same rule as the sidecar's `is_remote`: anything not on this machine.
bool isRemote(String baseUrl) {
  final host = Uri.tryParse(baseUrl)?.host ?? '';
  return !{'localhost', '127.0.0.1', '::1', '0.0.0.0'}.contains(host);
}

Future<void> showProviderSettings(
  BuildContext context,
  SidecarClient sidecar,
) => showDialog(
  context: context,
  barrierColor: ColorManager.scrimBarrier,
  builder: (_) => Dialog(
    backgroundColor: Colors.transparent,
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
  String preset = 'ollama';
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
    widget.sidecar.send('GET', '/settings').then((s) {
      if (!mounted) return;
      setState(() {
        preset = s['preset'] as String;
        url.text = s['base_url'] as String;
        analysisModel = s['analysis_model'] as String;
        chatModel = s['chat_model'] as String;
        keySet = s['api_key_set'] as bool;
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
      status = model.isEmpty ? 'Connecting…' : 'Checking $model…';
      hint = null;
    });
    final r = await widget.sidecar.send('POST', '/llm/test', {
      'base_url': url.text.trim(),
      if (key.text.isNotEmpty) 'api_key': key.text,
      'model': model,
    });
    if (!mounted) return false;
    final ok = r['ok'] as bool;
    setState(() {
      busy = false;
      failed = !ok;
      if (r['models'] case final List m) models = m.cast<String>();
      hint = r['hint'] as String?;
      status = !ok
          ? r['error'] as String
          : model.isEmpty
          ? 'Connected · ${models.length} models'
          : '$model works · JSON mode: ${r['mode']}';
    });
    return ok;
  }

  Future<void> save() async {
    await widget.sidecar.send('PUT', '/settings', {
      'preset': preset,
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
        models.isEmpty
            ? 'Test the connection to list models'
            : 'Choose a model',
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
    final remote = isRemote(url.text.trim());
    final host = Uri.tryParse(url.text.trim())?.host ?? '';
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSize.dialogMaxWidth),
      child: GlassPanel(
        padding: const EdgeInsets.all(AppScale.s24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Language model',
                style: TextStyle(
                  fontSize: AppFontSize.s22,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppScale.s16),
              Wrap(
                spacing: AppScale.s8,
                runSpacing: AppScale.s8,
                children: [
                  for (final MapEntry(key: id, value: (name, base))
                      in presets.entries)
                    ChoiceChip(
                      label: Text(name),
                      selected: preset == id,
                      onSelected: (_) => setState(() {
                        preset = id;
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
                decoration: const InputDecoration(labelText: 'Base URL'),
                onChanged: (_) => preset = 'custom',
              ),
              TextField(
                controller: key,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'API key',
                  hintText: keySet
                      ? 'Saved in the system keychain'
                      : (remote ? '' : 'Not needed for local servers'),
                ),
              ),
              const SizedBox(height: AppScale.s12),
              _modelPicker(
                'Analysis model',
                analysisModel,
                (m) => analysisModel = m,
              ),
              _modelPicker(
                'Chat model',
                chatModel,
                (m) => chatModel = m,
                emptyLabel: 'Same as analysis',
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
                    'Subtitle text and your questions are sent to $host. '
                    'Video and audio never leave this computer.',
                  ),
                ),
              ],
              if (status != null) ...[
                const SizedBox(height: AppScale.s16),
                Text(
                  status!,
                  style: TextStyle(
                    color: failed ? ColorManager.error : ColorManager.muted,
                  ),
                ),
              ],
              if (hint != null)
                Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        hint!,
                        style: const TextStyle(fontFamily: FontConstants.mono),
                      ),
                    ),
                    CtlButton(
                      label: 'Copy',
                      onPressed: () =>
                          Clipboard.setData(ClipboardData(text: hint!)),
                      child: const Icon(Icons.copy_rounded, size: AppScale.s18),
                    ),
                  ],
                ),
              const SizedBox(height: AppScale.s20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: busy ? null : () => test(),
                    child: const Text('Test connection'),
                  ),
                  const SizedBox(width: AppScale.s8),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: AppScale.s8),
                  FilledButton(
                    onPressed: busy ? null : save,
                    child: const Text('Save'),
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
