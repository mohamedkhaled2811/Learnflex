import 'package:flutter/material.dart';
import 'package:learnflex/core/design/values_manager.dart';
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
  late final text = TextEditingController(text: widget.notes);

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Note on “${widget.term}”'),
    content: SizedBox(
      width: AppScale.s420,
      child: TextField(
        controller: text,
        autofocus: true,
        maxLines: 5,
        minLines: 3,
        decoration: const InputDecoration(
          hintText: 'Anything that helps you remember it',
        ),
      ),
    ),
    actions: [
      PillButton(
        label: 'Cancel',
        ghost: true,
        onPressed: () => Navigator.pop(context),
      ),
      PillButton(
        label: 'Save',
        onPressed: () => Navigator.pop(context, text.text.trim()),
      ),
    ],
  );
}
