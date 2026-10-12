import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/error/failure.dart';
import 'core/sidecar/sidecar_client.dart';
import 'features/llm_tracing/presentation/bloc/llm_tracing_bloc.dart';
import 'features/llm_tracing/presentation/widgets/llm_tracing_settings_tile.dart';
import 'glass.dart';
import 'theme.dart';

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
  LlmTracingBloc llmTracingBloc,
) => showDialog(
  context: context,
  barrierColor: Colors.black54,
  builder: (_) => BlocProvider.value(
    value: llmTracingBloc,
    child: Dialog(
      backgroundColor: Colors.transparent,
      child: ProviderSettings(sidecar: sidecar, llmTracingBloc: llmTracingBloc),
    ),
  ),
);

class ProviderSettings extends StatefulWidget {
  const ProviderSettings({
    super.key,
    required this.sidecar,
    required this.llmTracingBloc,
  });

  final SidecarClient sidecar;
  final LlmTracingBloc llmTracingBloc;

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
    widget.llmTracingBloc.add(const LlmTracingLoadRequested());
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
    late final Map<String, dynamic> r;
    try {
      r = await widget.sidecar.send('POST', '/llm/test', {
        'base_url': url.text.trim(),
        if (key.text.isNotEmpty) 'api_key': key.text,
        'model': model,
      });
    } catch (error) {
      _showFailure(error);
      return false;
    }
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
    try {
      await widget.sidecar.send('PUT', '/settings', {
        'preset': preset,
        'base_url': url.text.trim(),
        'analysis_model': analysisModel,
        'chat_model': chatModel,
        if (key.text.isNotEmpty) 'api_key': key.text,
      });
    } catch (error) {
      _showFailure(error);
      return;
    }
    // Test each chosen model once, which also stores the JSON mode it supports.
    for (final m in {analysisModel, chatModel}.where((m) => m.isNotEmpty)) {
      if (!await test(model: m)) return; // stay open and show why
    }
    if (mounted) Navigator.pop(context);
  }

  void _showFailure(Object error) {
    if (!mounted) return;
    setState(() {
      busy = false;
      failed = true;
      status = error is Failure ? error.message : error.toString();
      hint = null;
    });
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
      constraints: const BoxConstraints(maxWidth: 560),
      child: GlassPanel(
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Language model',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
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
              const SizedBox(height: 12),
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
              const SizedBox(height: 12),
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
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Tokens.expression.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Subtitle text and your questions are sent to $host. '
                    'Video and audio never leave this computer.',
                  ),
                ),
              ],
              const Divider(height: 24),
              const LlmTracingSettingsTile(),
              if (status != null) ...[
                const SizedBox(height: 16),
                Text(
                  status!,
                  style: TextStyle(
                    color: failed ? Colors.redAccent : Tokens.muted,
                  ),
                ),
              ],
              if (hint != null)
                Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        hint!,
                        style: const TextStyle(fontFamily: 'monospace'),
                      ),
                    ),
                    CtlButton(
                      label: 'Copy',
                      onPressed: () =>
                          Clipboard.setData(ClipboardData(text: hint!)),
                      child: const Icon(Icons.copy_rounded, size: 18),
                    ),
                  ],
                ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: busy ? null : () => test(),
                    child: const Text('Test connection'),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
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
