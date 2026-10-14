import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/translations.dart';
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
        suggestedName: 'learnflex-vocabulary.csv',
        acceptedTypeGroups: [
          XTypeGroup(label: tr(AppStrings.csvFiles), extensions: const ['csv']),
        ],
      ))?.path;
    } else {
      final dir = await getDirectoryPath(
        confirmButtonText: tr(AppStrings.exportHere),
      );
      if (dir != null) path = '$dir${Platform.pathSeparator}Learnflex';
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
    Navigator.pop(
      context,
      trCount(
        result.written,
        AppStrings.exportedWordsOne,
        AppStrings.exportedWordsOther,
        values: {'path': path},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final films = context.watch<VocabularyCubit>().state.films;
    return AlertDialog(
      title: Text(
        tr(csv ? AppStrings.exportAsCsv : AppStrings.exportAsObsidian),
      ),
      content: SizedBox(
        width: AppScale.s440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr(AppStrings.wordsHeading), style: AppTextStyles.muted),
            const SizedBox(height: AppScale.s8),
            Wrap(
              spacing: AppScale.s8,
              runSpacing: AppScale.s8,
              children: [
                FilterPill(
                  tr(AppStrings.allVocabulary),
                  on: film == null,
                  onTap: () => setState(() => film = null),
                ),
                for (final f in films)
                  FilterPill(
                    tr(
                      AppStrings.filmChoice,
                      values: {'title': f.title, 'count': f.count},
                    ),
                    on: film == f.mediaId,
                    onTap: () => setState(() => film = f.mediaId),
                  ),
              ],
            ),
            const SizedBox(height: AppScale.s14),
            Text(
              tr(csv ? AppStrings.csvBlurb : AppStrings.obsidianBlurb),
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
          label: tr(AppStrings.cancel),
          ghost: true,
          onPressed: () => Navigator.pop(context),
        ),
        PillButton(
          label: tr(busy ? AppStrings.exporting : AppStrings.chooseWhere),
          onPressed: busy ? null : run,
        ),
      ],
    );
  }
}
