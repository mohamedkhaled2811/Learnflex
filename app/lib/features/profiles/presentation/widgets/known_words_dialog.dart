import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/di/injection.dart';
import 'package:learnflex/core/strings/l10n.dart';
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
  /// The paste box: room for a handful of words without making the dialog tall.
  static const _minLines = 5;
  static const _maxLines = 8;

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
      acceptedTypeGroups: [
        XTypeGroup(
          label: context.l10n.wordLists,
          extensions: const ['csv', 'txt'],
        ),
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
    Navigator.pop(context, context.l10n.markedWords(added));
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<KnownWordsCubit, KnownWordsState>(
        builder: (context, state) {
          final n = words.length;
          return AlertDialog(
            // No blur behind a dialog, so the glass fill would show the screen under it.
            backgroundColor: ColorManager.menuSurface,
            title: Text(context.l10n.importKnownWords),
            content: SizedBox(
              width: AppScale.s460,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    context.l10n.importKnownWordsBlurb,
                    style: AppTextStyles.muted,
                  ),
                  const SizedBox(height: AppScale.s12),
                  TextField(
                    controller: text,
                    minLines: _minLines,
                    maxLines: _maxLines,
                    onChanged: (_) => setState(() {
                      fromFile = null;
                      fileName = null;
                    }),
                    decoration: InputDecoration(
                      hintText: context.l10n.pasteWordsHint,
                    ),
                  ),
                  const SizedBox(height: AppScale.s8),
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: state.busy ? null : chooseFile,
                        icon: const Icon(
                          AppIcons.uploadFile,
                          size: AppScale.s18,
                        ),
                        label: Text(context.l10n.chooseWordList),
                      ),
                      const Spacer(),
                      Text(
                        fileName == null
                            ? context.l10n.wordsCount(n)
                            : context.l10n.wordsFromFile(fileName!, n),
                        style: AppTextStyles.muted,
                      ),
                    ],
                  ),
                  if (state.error case final String error)
                    Text(error, style: AppTextStyles.error),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(context.l10n.cancel),
              ),
              FilledButton(
                onPressed: state.busy || n == 0 ? null : run,
                child: Text(
                  state.busy
                      ? context.l10n.marking
                      : context.l10n.markCountKnown(n),
                ),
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
