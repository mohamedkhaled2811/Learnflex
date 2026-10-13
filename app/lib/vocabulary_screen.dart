import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import 'clip_player.dart';
import 'core/sidecar/sidecar_client.dart';
import 'glass.dart';
import 'known_words_dialog.dart';
import 'languages.dart';
import 'profile.dart';
import 'review_screen.dart';
import 'theme.dart';
import 'vocabulary.dart';

const _statuses = [null, 'learning', 'known', 'unknown'];
const _sorts = {
  'newest': 'Newest',
  'oldest': 'Oldest',
  'az': 'A–Z',
  'due': 'Due for review',
};
const _since = {null: 'Any time', 7: 'Last 7 days', 30: 'Last 30 days'};

String kindLabel(String kind) => kind.replaceAll('_', ' ');

/// Every word the active learner saved: search, filters, play clip, notes, export, review.
class VocabularyScreen extends StatefulWidget {
  const VocabularyScreen({
    super.key,
    required this.sidecar,
    required this.profiles,
  });

  final SidecarClient sidecar;
  final Profiles profiles;

  @override
  State<VocabularyScreen> createState() => _VocabularyScreenState();
}

class _VocabularyScreenState extends State<VocabularyScreen> {
  late final model = VocabularyModel(widget.sidecar)..addListener(_changed);
  final search = TextEditingController();
  final scroll = ScrollController();
  Timer? searchDelay;

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    model.refresh();
    model.loadSummary();
    scroll.addListener(() {
      if (scroll.position.extentAfter < 400) model.loadMore();
    });
  }

  @override
  void dispose() {
    searchDelay?.cancel();
    model.dispose();
    search.dispose();
    scroll.dispose();
    super.dispose();
  }

  void filter(VoidCallback change) {
    change();
    model.refresh();
  }

  void onSearch(String text) {
    searchDelay?.cancel();
    searchDelay = Timer(
      const Duration(milliseconds: 250),
      () => filter(() => model.query = text.trim()),
    );
  }

  void snack(String text, {SnackBarAction? action}) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(text),
          action: action,
          duration: const Duration(seconds: 5),
        ),
      );

  Future<void> toggleKnown(VocabEntry e) async {
    try {
      await model.setStatus(e, e.status == 'known' ? 'learning' : 'known');
    } catch (err) {
      snack("Couldn't change “${e.term}”: $err");
    }
  }

  /// Gone at once; deleted for good only if Undo isn't pressed within 5 s.
  void delete(VocabEntry e) {
    final at = model.hide(e);
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    messenger
        .showSnackBar(
          SnackBar(
            content: Text('Deleted “${e.term}”'),
            duration: const Duration(seconds: 5),
            persist: false, // a snackbar with an action stays up otherwise
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () => model.unhide(e, at),
            ),
          ),
        )
        .closed
        .then((reason) {
          if (reason == SnackBarClosedReason.action) return;
          model.deleteForGood(e).catchError((Object err) {
            model.unhide(e, at);
            if (mounted) snack("Couldn't delete “${e.term}”: $err");
          });
        });
  }

  Future<void> editNotes(VocabEntry e) async {
    final notes = await showDialog<String>(
      context: context,
      builder: (context) => _NotesDialog(term: e.term, notes: e.notes ?? ''),
    );
    if (notes == null) return;
    try {
      await model.saveNotes(e, notes);
    } catch (err) {
      snack("Couldn't save the note: $err");
    }
  }

  Future<void> export() async {
    final written = await showDialog<String>(
      context: context,
      builder: (context) =>
          _ExportDialog(model: model, initialFilm: model.mediaId),
    );
    if (written != null) snack(written);
  }

  Future<void> importKnown() async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => KnownWordsDialog(sidecar: widget.sidecar),
    );
    if (result == null) return;
    snack(result);
    model.refresh(); // statuses may have changed
  }

  Future<void> review() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReviewScreen(
          sidecar: widget.sidecar,
          nativeRtl: isRtl(widget.profiles.active.nativeLang),
        ),
      ),
    );
    model.refresh(); // grades change statuses and due dates
    model.loadSummary();
  }

  Widget _menu<T>({
    required String label,
    required T value,
    required Map<T, String> options,
    required ValueChanged<T> onSelected,
  }) => PopupMenuButton<T>(
    tooltip: label,
    initialValue: value,
    onSelected: onSelected,
    itemBuilder: (_) => [
      for (final MapEntry(:key, :value) in options.entries)
        PopupMenuItem(value: key, child: Text(value)),
    ],
    child: _Pill('$label: ${options[value]} ▾'),
  );

  @override
  Widget build(BuildContext context) {
    final nativeRtl = isRtl(widget.profiles.active.nativeLang);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Tokens.inset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  CtlButton(
                    label: 'Back to the player',
                    onPressed: () => Navigator.pop(context),
                    child: const Icon(Icons.chevron_left_rounded),
                  ),
                  Text.rich(
                    TextSpan(
                      text: 'Vocabulary',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                      ),
                      children: [
                        TextSpan(
                          text: '  ·  ${model.total} words',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                            color: Tokens.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 320,
                    child: TextField(
                      controller: search,
                      onChanged: onSearch,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search_rounded),
                        hintText: 'Search words, translations, notes…',
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: model.dueCount == 0 ? null : review,
                    icon: const Icon(Icons.school_outlined, size: 18),
                    label: Text('Review ${model.dueCount} due'),
                  ),
                  OutlinedButton.icon(
                    onPressed: model.total == 0 ? null : export,
                    icon: const Icon(Icons.ios_share_rounded, size: 18),
                    label: const Text('Export'),
                  ),
                  TextButton.icon(
                    onPressed: importKnown,
                    icon: const Icon(
                      Icons.playlist_add_check_rounded,
                      size: 18,
                    ),
                    label: const Text('Import known words'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  PillTabs(
                    labels: const ['All', 'Learning', 'Known', 'Unknown'],
                    selected: _statuses.indexOf(model.status),
                    onChanged: (i) => filter(() => model.status = _statuses[i]),
                  ),
                  _menu<String?>(
                    label: 'Type',
                    value: model.kind,
                    options: {
                      null: 'any',
                      for (final k in kinds) k: kindLabel(k),
                    },
                    onSelected: (k) => filter(() => model.kind = k),
                  ),
                  _menu<String?>(
                    label: 'Film',
                    value: model.mediaId,
                    options: {
                      null: 'any',
                      for (final f in model.films) f.mediaId: f.title,
                    },
                    onSelected: (m) => filter(() => model.mediaId = m),
                  ),
                  _menu<int?>(
                    label: 'Added',
                    value: model.sinceDays,
                    options: _since,
                    onSelected: (d) => filter(() => model.sinceDays = d),
                  ),
                  _menu<String>(
                    label: 'Sort',
                    value: model.sort,
                    options: _sorts,
                    onSelected: (s) => filter(() => model.sort = s),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (model.loading && model.entries.isEmpty)
                const LinearProgressIndicator(minHeight: 2),
              if (model.error != null)
                Text(
                  "Couldn't load the vocabulary: ${model.error}",
                  style: const TextStyle(color: Colors.redAccent),
                ),
              Expanded(
                child: GlassPanel(
                  child: model.entries.isEmpty && !model.loading
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'No saved words here yet. Press Save on any card while watching.',
                              style: TextStyle(color: Tokens.muted),
                            ),
                          ),
                        )
                      : ListView.separated(
                          controller: scroll,
                          itemCount: model.entries.length,
                          separatorBuilder: (_, _) => const Divider(
                            height: 1,
                            color: Tokens.glassBorder,
                          ),
                          itemBuilder: (_, i) {
                            final e = model.entries[i];
                            return _VocabRow(
                              entry: e,
                              nativeRtl: nativeRtl,
                              onPlay: () => showClip(context, e),
                              onToggleKnown: () => toggleKnown(e),
                              onNotes: () => editNotes(e),
                              onDelete: () => delete(e),
                            );
                          },
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    height: 36,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .06),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: const TextStyle(color: Tokens.muted, fontWeight: FontWeight.w500),
    ),
  );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.color);

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .16),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: .5,
        color: color,
      ),
    ),
  );
}

Color statusColor(String status) => switch (status) {
  'known' => Tokens.good,
  'learning' => Tokens.expression,
  _ => Tokens.muted,
};

class _VocabRow extends StatelessWidget {
  const _VocabRow({
    required this.entry,
    required this.nativeRtl,
    required this.onPlay,
    required this.onToggleKnown,
    required this.onNotes,
    required this.onDelete,
  });

  final VocabEntry entry;
  final bool nativeRtl;
  final VoidCallback onPlay, onToggleKnown, onNotes, onDelete;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    const muted = TextStyle(color: Tokens.muted);
    final saved = MaterialLocalizations.of(context).formatShortDate(e.savedAt);
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              e.term,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
            ),
            if (e.ipa case final String ipa when ipa.isNotEmpty)
              Text(ipa, style: muted),
            _Tag(
              kindLabel(e.kind),
              e.kind == 'word' ? Tokens.accentSoft : Tokens.expression,
            ),
            _Tag(e.status, statusColor(e.status)),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          e.translation,
          textDirection: nativeRtl ? TextDirection.rtl : TextDirection.ltr,
          style: Tokens.arabic.copyWith(
            fontSize: 17,
            color: Tokens.translation,
          ),
        ),
        if (e.explanation.isNotEmpty)
          Text(
            e.explanation,
            textDirection: nativeRtl ? TextDirection.rtl : TextDirection.ltr,
            style: Tokens.arabic.copyWith(color: Tokens.muted),
          ),
        const SizedBox(height: 6),
        HighlightedLine(
          sentence: '“${e.sentence}”',
          term: e.term,
          style: const TextStyle(fontStyle: FontStyle.italic),
        ),
        const SizedBox(height: 4),
        Text(
          [
            e.mediaTitle ?? 'Unknown film',
            if (e.start != null) clock(e.start!),
            'saved $saved',
          ].join('  ·  '),
          style: muted.copyWith(fontSize: 13),
        ),
        if (e.notes case final String notes when notes.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .04),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(notes),
          ),
      ],
    );
    final actions = Wrap(
      spacing: 4,
      runSpacing: 4,
      alignment: WrapAlignment.end,
      children: [
        Tooltip(
          message: e.canPlay ? '' : 'The file has moved or been deleted',
          child: FilledButton.tonalIcon(
            onPressed: e.canPlay ? onPlay : null,
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: Text(e.canPlay ? 'Play clip' : 'File missing'),
          ),
        ),
        TextButton.icon(
          onPressed: onToggleKnown,
          icon: Icon(
            e.status == 'known' ? Icons.undo_rounded : Icons.check_rounded,
            size: 18,
          ),
          label: Text(e.status == 'known' ? 'Learning' : 'Mark known'),
        ),
        TextButton.icon(
          onPressed: onNotes,
          icon: const Icon(Icons.edit_note_rounded, size: 18),
          label: const Text('Note'),
        ),
        IconButton(
          tooltip: 'Delete',
          onPressed: onDelete,
          icon: const Icon(Icons.delete_outline_rounded, size: 20),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: LayoutBuilder(
        builder: (context, box) => box.maxWidth < 640
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [details, const SizedBox(height: 8), actions],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: details),
                  const SizedBox(width: 16),
                  SizedBox(width: 240, child: actions),
                ],
              ),
      ),
    );
  }
}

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
      width: 420,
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
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, text.text.trim()),
        child: const Text('Save'),
      ),
    ],
  );
}

/// CSV or an Obsidian collection, of everything or one film. Pops with the result message.
class _ExportDialog extends StatefulWidget {
  const _ExportDialog({required this.model, required this.initialFilm});

  final VocabularyModel model;
  final String? initialFilm;

  @override
  State<_ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<_ExportDialog> {
  String format = 'csv';
  late String? film = widget.initialFilm;
  bool busy = false;
  String? error;

  Future<void> run() async {
    String? path;
    if (format == 'csv') {
      path = (await getSaveLocation(
        suggestedName: 'learnflex-vocabulary.csv',
        acceptedTypeGroups: const [
          XTypeGroup(label: 'CSV', extensions: ['csv']),
        ],
      ))?.path;
    } else {
      final dir = await getDirectoryPath(confirmButtonText: 'Export here');
      // A subfolder, so the notes don't scatter over the vault's top level.
      if (dir != null) path = '$dir${Platform.pathSeparator}Learnflex';
    }
    if (path == null || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final n = await widget.model.export(format, path, mediaId: film);
      if (mounted) Navigator.pop(context, 'Exported $n words to $path');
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
    final films = widget.model.films;
    return AlertDialog(
      title: const Text('Export vocabulary'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Format', style: TextStyle(color: Tokens.muted)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('CSV'),
                  selected: format == 'csv',
                  onSelected: (_) => setState(() => format = 'csv'),
                ),
                ChoiceChip(
                  label: const Text('Obsidian collection'),
                  selected: format == 'obsidian',
                  onSelected: (_) => setState(() => format = 'obsidian'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String?>(
              initialValue: film,
              decoration: const InputDecoration(labelText: 'Words'),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('All vocabulary'),
                ),
                for (final f in films)
                  DropdownMenuItem(
                    value: f.mediaId,
                    child: Text(
                      '${f.title} (${f.count})',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => film = v),
            ),
            const SizedBox(height: 12),
            Text(
              format == 'csv'
                  ? 'One spreadsheet file. Opens in Excel, Numbers or Google Sheets.'
                  : 'A note per word plus an index note, in a "Learnflex" folder inside '
                        'the folder you pick. Notes with the same name there are replaced.',
              style: const TextStyle(color: Tokens.muted),
            ),
            if (error != null) ...[
              const SizedBox(height: 10),
              Text(error!, style: const TextStyle(color: Colors.redAccent)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: busy ? null : run,
          child: Text(busy ? 'Exporting…' : 'Choose where…'),
        ),
      ],
    );
  }
}
