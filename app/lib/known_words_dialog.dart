import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import 'core/design/color_manager.dart';
import 'core/sidecar/sidecar_client.dart';

/// Words from a pasted list (split on new lines and commas) or a file (the first column of each row).
// ponytail: no quoted CSV fields; a word list never needs them. Add a CSV parser if one does.
List<String> wordsFrom(String text, {bool firstColumn = false}) => [
  for (final line in const LineSplitter().convert(text))
    for (final w
        in firstColumn ? [line.split(RegExp('[,;\t]')).first] : line.split(','))
      if (w.trim().isNotEmpty) w.trim(),
];

/// Marks a list of words known for the active learner. Pops with the result message.
class KnownWordsDialog extends StatefulWidget {
  const KnownWordsDialog({super.key, required this.sidecar});

  final SidecarClient sidecar;

  @override
  State<KnownWordsDialog> createState() => _KnownWordsDialogState();
}

class _KnownWordsDialogState extends State<KnownWordsDialog> {
  final text = TextEditingController();
  List<String>? fromFile; // set when a file was loaded; pasting clears it
  String? fileName;
  bool busy = false;
  String? error;

  List<String> get words => fromFile ?? wordsFrom(text.text);

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  Future<void> chooseFile() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Word lists', extensions: ['csv', 'txt']),
      ],
    );
    if (file == null) return;
    final content = await file.readAsString();
    setState(() {
      fileName = file.name;
      fromFile = wordsFrom(content, firstColumn: true);
      text.clear();
    });
  }

  Future<void> run() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final res = await widget.sidecar.send(
        'POST',
        '/profiles/active/known-words',
        {'words': words},
      );
      if (mounted) {
        Navigator.pop(context, 'Marked ${res['added']} new words as known');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = words.length;
    return AlertDialog(
      title: const Text('Import known words'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              "Words you already know won't become cards. Words you are "
              'learning keep that status.',
              style: TextStyle(color: ColorManager.muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: text,
              minLines: 5,
              maxLines: 8,
              onChanged: (_) => setState(() {
                fromFile = null;
                fileName = null;
              }),
              decoration: const InputDecoration(
                hintText: 'Paste words, one per line or separated by commas',
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton.icon(
                  onPressed: busy ? null : chooseFile,
                  icon: const Icon(Icons.upload_file_rounded, size: 18),
                  label: const Text('Choose a CSV or text file…'),
                ),
                const Spacer(),
                Text(
                  fileName == null ? '$n words' : '$n words from $fileName',
                  style: const TextStyle(color: ColorManager.muted),
                ),
              ],
            ),
            if (error != null)
              Text(error!, style: const TextStyle(color: Colors.redAccent)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: busy || n == 0 ? null : run,
          child: Text(busy ? 'Marking…' : 'Mark $n as known'),
        ),
      ],
    );
  }
}
