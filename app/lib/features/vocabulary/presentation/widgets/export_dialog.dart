import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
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
        acceptedTypeGroups: const [
          XTypeGroup(label: 'CSV', extensions: ['csv']),
        ],
      ))?.path;
    } else {
      final dir = await getDirectoryPath(confirmButtonText: 'Export here');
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
    Navigator.pop(context, 'Exported ${result.written} words to $path');
  }

  @override
  Widget build(BuildContext context) {
    final films = context.watch<VocabularyCubit>().state.films;
    return AlertDialog(
      title: Text(csv ? 'Export as CSV' : 'Export as Obsidian collection'),
      content: SizedBox(
        width: AppScale.s440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Words', style: TextStyle(color: ColorManager.muted)),
            const SizedBox(height: AppScale.s8),
            Wrap(
              spacing: AppScale.s8,
              runSpacing: AppScale.s8,
              children: [
                FilterPill(
                  'All vocabulary',
                  on: film == null,
                  onTap: () => setState(() => film = null),
                ),
                for (final f in films)
                  FilterPill(
                    '${f.title} (${f.count})',
                    on: film == f.mediaId,
                    onTap: () => setState(() => film = f.mediaId),
                  ),
              ],
            ),
            const SizedBox(height: AppScale.s14),
            Text(
              csv
                  ? 'One spreadsheet file. Opens in Excel, Numbers or Google Sheets.'
                  : 'A note per word plus an index note, in a "Learnflex" folder inside '
                        'the folder you pick. Notes with the same name there are replaced.',
              style: const TextStyle(color: ColorManager.muted),
            ),
            if (error case final String message) ...[
              const SizedBox(height: AppScale.s10),
              Text(message, style: const TextStyle(color: ColorManager.error)),
            ],
          ],
        ),
      ),
      actions: [
        PillButton(
          label: 'Cancel',
          ghost: true,
          onPressed: () => Navigator.pop(context),
        ),
        PillButton(
          label: busy ? 'Exporting…' : 'Choose where…',
          onPressed: busy ? null : run,
        ),
      ],
    );
  }
}
