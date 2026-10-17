import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/assets_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/vocabulary/presentation/cubit/vocabulary_cubit.dart';

/// Exports as CSV or as an Obsidian collection, all of the vocabulary or one
/// film. Reads [VocabularyCubit] from the tree, so the caller provides it.
class ExportDialog extends StatefulWidget {
  const ExportDialog({
    super.key,
    required this.format,
    required this.initialFilm,
  });

  /// 'csv' or 'obsidian'.
  final String format;
  final String? initialFilm;

  @override
  State<ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<ExportDialog> {
  late String? film = widget.initialFilm;
  bool busy = false;
  String? error;

  bool get csv => widget.format == 'csv';

  Future<void> run() async {
    String? path;
    if (csv) {
      path = (await getSaveLocation(
        suggestedName: ExportPath.csvName,
        acceptedTypeGroups: [
          XTypeGroup(label: context.l10n.csvFiles, extensions: const ['csv']),
        ],
      ))?.path;
    } else {
      final dir = await getDirectoryPath(
        confirmButtonText: context.l10n.exportHere,
      );
      if (dir != null) path = ExportPath.obsidianIn(dir);
    }
    if (path == null || !mounted) return;
    final cubit = context.read<VocabularyCubit>();
    setState(() {
      busy = true;
      error = null;
    });
    final result = await cubit.export(
      format: widget.format,
      path: path,
      mediaId: film,
    );
    if (!mounted) return;
    if (result.error case final String message) {
      setState(() {
        busy = false;
        error = message;
      });
      return;
    }
    Navigator.pop(context, context.l10n.exportedWords(path, result.written));
  }

  @override
  Widget build(BuildContext context) {
    final films = context.watch<VocabularyCubit>().state.films;
    return AlertDialog(
      // No blur behind a dialog, so the glass fill would show the screen under it.
      backgroundColor: ColorManager.menuSurface,
      title: Text(
        csv ? context.l10n.exportAsCsv : context.l10n.exportAsObsidian,
      ),
      content: SizedBox(
        width: AppScale.s440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.l10n.wordsHeading, style: AppTextStyles.muted),
            const SizedBox(height: AppScale.s8),
            Wrap(
              spacing: AppScale.s8,
              runSpacing: AppScale.s8,
              children: [
                FilterPill(
                  context.l10n.allVocabulary,
                  on: film == null,
                  onTap: () => setState(() => film = null),
                ),
                for (final f in films)
                  FilterPill(
                    context.l10n.filmChoice(f.title, f.count),
                    on: film == f.mediaId,
                    onTap: () => setState(() => film = f.mediaId),
                  ),
              ],
            ),
            const SizedBox(height: AppScale.s14),
            Text(
              csv ? context.l10n.csvBlurb : context.l10n.obsidianBlurb,
              style: AppTextStyles.muted,
            ),
            if (error case final String message) ...[
              const SizedBox(height: AppScale.s10),
              Text(message, style: AppTextStyles.error),
            ],
          ],
        ),
      ),
      actions: [
        PillButton(
          label: context.l10n.cancel,
          ghost: true,
          onPressed: () => Navigator.pop(context),
        ),
        PillButton(
          label: busy ? context.l10n.exporting : context.l10n.chooseWhere,
          onPressed: busy ? null : run,
        ),
      ],
    );
  }
}
