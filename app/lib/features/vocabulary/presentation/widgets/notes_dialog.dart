import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';

/// Asks for the note on one saved word. Pops with the text, or null when cancelled.
Future<String?> showNotesDialog(BuildContext context, VocabEntry entry) =>
    showDialog<String>(
      context: context,
      builder: (context) =>
          _NotesDialog(term: entry.term, notes: entry.notes ?? ''),
    );

class _NotesDialog extends StatefulWidget {
  const _NotesDialog({required this.term, required this.notes});

  final String term;
  final String notes;

  @override
  State<_NotesDialog> createState() => _NotesDialogState();
}

class _NotesDialogState extends State<_NotesDialog> {
  /// The note box: room to write, without pushing the buttons off screen.
  static const _minLines = 3;
  static const _maxLines = 5;

  late final text = TextEditingController(text: widget.notes);

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    // No blur behind a dialog, so the glass fill would show the screen under it.
    backgroundColor: ColorManager.menuSurface,
    title: Text(context.l10n.noteOn(widget.term)),
    content: SizedBox(
      width: AppScale.s420,
      child: TextField(
        controller: text,
        autofocus: true,
        maxLines: _maxLines,
        minLines: _minLines,
        decoration: InputDecoration(hintText: context.l10n.noteHint),
      ),
    ),
    actions: [
      PillButton(
        label: context.l10n.cancel,
        ghost: true,
        onPressed: () => Navigator.pop(context),
      ),
      PillButton(
        label: context.l10n.save,
        onPressed: () => Navigator.pop(context, text.text.trim()),
      ),
    ],
  );
}
