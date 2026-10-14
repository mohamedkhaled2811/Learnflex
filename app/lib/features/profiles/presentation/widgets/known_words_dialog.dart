import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/di/injection.dart';
import 'package:learnflex/features/profiles/domain/known_words.dart';
import 'package:learnflex/features/profiles/presentation/cubit/known_words_cubit.dart';
import 'package:learnflex/features/profiles/presentation/cubit/known_words_state.dart';

/// Asks for a list of words to mark known, and marks them for the active learner.
class KnownWordsDialog extends StatefulWidget {
  const KnownWordsDialog({super.key});

  @override
  State<KnownWordsDialog> createState() => _KnownWordsDialogState();
}

class _KnownWordsDialogState extends State<KnownWordsDialog> {
  final text = TextEditingController();

  /// The words read from a chosen file, or null while the text field is the
  /// source.
  List<String>? fromFile;
  String? fileName;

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
    if (!mounted) return;
    setState(() {
      fileName = file.name;
      fromFile = wordsFrom(content, firstColumn: true);
      text.clear();
    });
  }

  Future<void> run() async {
    final added = await context.read<KnownWordsCubit>().mark(words);
    if (added == null || !mounted) return;
    Navigator.pop(context, 'Marked $added new words as known');
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<KnownWordsCubit, KnownWordsState>(
    builder: (context, state) {
      final n = words.length;
      return AlertDialog(
        title: const Text('Import known words'),
        content: SizedBox(
          width: AppScale.s460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                "Words you already know won't become cards. Words you are "
                'learning keep that status.',
                style: TextStyle(color: ColorManager.muted),
              ),
              const SizedBox(height: AppScale.s12),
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
              const SizedBox(height: AppScale.s8),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: state.busy ? null : chooseFile,
                    icon: const Icon(
                      Icons.upload_file_rounded,
                      size: AppScale.s18,
                    ),
                    label: const Text('Choose a CSV or text file…'),
                  ),
                  const Spacer(),
                  Text(
                    fileName == null ? '$n words' : '$n words from $fileName',
                    style: const TextStyle(color: ColorManager.muted),
                  ),
                ],
              ),
              if (state.error case final String error)
                Text(error, style: const TextStyle(color: ColorManager.error)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: state.busy || n == 0 ? null : run,
            child: Text(state.busy ? 'Marking…' : 'Mark $n as known'),
          ),
        ],
      );
    },
  );
}

/// Shows the import dialog; returns its result message, or null when cancelled.
Future<String?> showKnownWordsDialog(BuildContext context) =>
    showDialog<String>(
      context: context,
      builder: (_) => BlocProvider(
        create: (_) => sl<KnownWordsCubit>(),
        child: const KnownWordsDialog(),
      ),
    );
