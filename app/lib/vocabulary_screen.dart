import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/typography_manager.dart';
import 'package:learnflex/core/format/clock.dart';

import 'clip_player.dart';
import 'core/sidecar/sidecar_client.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'known_words_dialog.dart';
import 'languages.dart';
import 'profile.dart';
import 'review_screen.dart';
import 'vocabulary.dart';

const _statuses = {
  null: 'All',
  'learning': 'Learning',
  'known': 'Known',
  'unknown': 'Unknown',
};
const _sorts = {
  'newest': 'newest',
  'oldest': 'oldest',
  'az': 'A–Z',
  'due': 'due for review',
};
const _since = {null: 'any time', 7: 'last 7 days', 30: 'last 30 days'};
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String kindLabel(String kind) => kind.replaceAll('_', ' ');

const _line = BorderSide(color: ColorManager.glassBorder);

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

  void snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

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

  Future<void> onExportMenu(String choice) async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => choice == 'import'
          ? KnownWordsDialog(sidecar: widget.sidecar)
          : _ExportDialog(
              model: model,
              format: choice,
              initialFilm: model.mediaId,
            ),
    );
    if (result == null) return;
    snack(result);
    if (choice == 'import') model.refresh(); // statuses may have changed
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

  /// A filter pill that opens its choices ("Type: any ⌄").
  Widget _menu<T>(
    String label,
    T value,
    Map<T, String> options,
    ValueChanged<T> onSelected,
  ) => PopupMenuButton<T>(
    tooltip: label,
    initialValue: value,
    onSelected: onSelected,
    borderRadius: BorderRadius.circular(999),
    itemBuilder: (_) => [
      for (final MapEntry(:key, :value) in options.entries)
        PopupMenuItem(value: key, child: Text(value)),
    ],
    child: FilterPill('$label: ${options[value]}', menu: true),
  );

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(14, 14, 20, 14),
    child: Row(
      children: [
        CtlButton(
          label: 'Back to the player',
          onPressed: () => Navigator.pop(context),
          child: const Icon(Icons.chevron_left_rounded),
        ),
        const SizedBox(width: 6),
        Text.rich(
          TextSpan(
            text: 'Vocabulary',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            children: [
              TextSpan(
                text: ' · ${model.total} words',
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w400,
                  color: ColorManager.muted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 24),
        Expanded(
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .06),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              children: [
                const Icon(Icons.search_rounded, size: 18, color: ColorManager.muted),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: search,
                    onChanged: onSearch,
                    style: const TextStyle(fontSize: 14.5),
                    decoration: const InputDecoration.collapsed(
                      hintText: 'Search words, translations, notes…',
                      hintStyle: TextStyle(color: ColorManager.muted, fontSize: 14.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        PillButton(
          label: 'Review ${model.dueCount} due',
          onPressed: model.dueCount == 0 ? null : review,
        ),
        const SizedBox(width: 12),
        PopupMenuButton<String>(
          tooltip: 'Export and import',
          onSelected: onExportMenu,
          borderRadius: BorderRadius.circular(999),
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'csv',
              enabled: model.total > 0,
              child: const Text('Export as CSV…'),
            ),
            PopupMenuItem(
              value: 'obsidian',
              enabled: model.total > 0,
              child: const Text('Export as Obsidian collection…'),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem(
              value: 'import',
              child: Text('Import known words…'),
            ),
          ],
          child: Container(
            height: 40,
            padding: const EdgeInsets.only(left: 18, right: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .07),
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Export',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                ),
                SizedBox(width: 2),
                Icon(Icons.keyboard_arrow_down_rounded, size: 20),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _filters() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final MapEntry(:key, :value) in _statuses.entries)
                FilterPill(
                  value,
                  on: model.status == key,
                  onTap: () => filter(() => model.status = key),
                ),
              _menu<String?>('Type', model.kind, {
                null: 'any',
                for (final k in kinds) k: kindLabel(k),
              }, (k) => filter(() => model.kind = k)),
              _menu<String?>('Film', model.mediaId, {
                null: 'any',
                for (final f in model.films) f.mediaId: f.title,
              }, (m) => filter(() => model.mediaId = m)),
              _menu<int?>(
                'Added',
                model.sinceDays,
                _since,
                (d) => filter(() => model.sinceDays = d),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _menu<String>(
          'Sort',
          model.sort,
          _sorts,
          (s) => filter(() => model.sort = s),
        ),
      ],
    ),
  );

  Widget _list() {
    final nativeRtl = isRtl(widget.profiles.active.nativeLang);
    if (model.error != null) {
      return _message(
        "Couldn't load the vocabulary: ${model.error}",
        color: Colors.redAccent,
      );
    }
    if (model.entries.isEmpty) {
      return model.loading
          ? const Align(
              alignment: Alignment.topCenter,
              child: LinearProgressIndicator(minHeight: 2),
            )
          : _message(
              'No saved words here yet. Press Save on any card while watching.',
            );
    }
    return ListView.builder(
      controller: scroll,
      itemCount: model.entries.length,
      itemBuilder: (_, i) {
        final e = model.entries[i];
        return _VocabRow(
          entry: e,
          last: i == model.entries.length - 1,
          nativeRtl: nativeRtl,
          onPlay: () => showClip(context, e),
          onToggleKnown: () => toggleKnown(e),
          onNotes: () => editNotes(e),
          onDelete: () => delete(e),
        );
      },
    );
  }

  Widget _message(String text, {Color color = ColorManager.muted}) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(text, style: TextStyle(color: color)),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Backdrop(
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: Padding(
              padding: const EdgeInsets.all(AppSize.inset),
              child: GlassPanel(
                radius: 18,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(),
                    const Divider(height: 1, color: ColorManager.glassBorder),
                    _filters(),
                    const Divider(height: 1, color: ColorManager.glassBorder),
                    Expanded(child: _list()),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

(Color, Color) kindColors(String kind) => kind == 'word'
    ? (ColorManager.accentSoft, ColorManager.accentSoft.withValues(alpha: .14))
    : (ColorManager.expression, ColorManager.expression.withValues(alpha: .14));

(Color, Color) statusColors(String status) => switch (status) {
  'known' => (const Color(0xFF6FD391), ColorManager.good.withValues(alpha: .18)),
  'learning' => (ColorManager.expression, ColorManager.expression.withValues(alpha: .16)),
  _ => (ColorManager.muted, Colors.white.withValues(alpha: .08)),
};

class _VocabRow extends StatelessWidget {
  const _VocabRow({
    required this.entry,
    required this.last,
    required this.nativeRtl,
    required this.onPlay,
    required this.onToggleKnown,
    required this.onNotes,
    required this.onDelete,
  });

  final VocabEntry entry;
  final bool last;
  final bool nativeRtl;
  final VoidCallback onPlay, onToggleKnown, onNotes, onDelete;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    const muted = TextStyle(color: ColorManager.muted);
    final dir = nativeRtl ? TextDirection.rtl : TextDirection.ltr;
    final (kindFg, kindBg) = kindColors(e.kind);
    final (statusFg, statusBg) = statusColors(e.status);
    final saved = '${e.savedAt.day} ${_months[e.savedAt.month - 1]}';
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
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            if (e.ipa case final String ipa when ipa.isNotEmpty)
              Text(ipa, style: muted.copyWith(fontSize: 13.5)),
            Tag(kindLabel(e.kind), color: kindFg, fill: kindBg),
            Tag(e.status, color: statusFg, fill: statusBg),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          e.translation,
          textDirection: dir,
          style: AppText.arabic.copyWith(
            fontSize: 17,
            color: ColorManager.translation,
          ),
        ),
        if (e.explanation.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            e.explanation,
            textDirection: dir,
            style: AppText.arabic.copyWith(fontSize: 14.5, color: ColorManager.muted),
          ),
        ],
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsetsDirectional.only(start: 12),
          decoration: const BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(color: ColorManager.glassBorder, width: 2),
            ),
          ),
          child: HighlightedLine(
            sentence: '"${e.sentence}"',
            term: e.term,
            style: const TextStyle(fontSize: 14.5, fontStyle: FontStyle.italic),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          [
            e.mediaTitle ?? 'Unknown film',
            if (e.start != null) clock(e.start!),
            'saved $saved',
          ].join(' · '),
          style: muted.copyWith(
            fontSize: 13,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        if (e.notes case final String notes when notes.isNotEmpty) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .04),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text('Note: $notes', style: const TextStyle(fontSize: 13)),
          ),
        ],
      ],
    );
    final actions = [
      if (e.canPlay)
        ActionPill(
          icon: Icons.play_arrow_rounded,
          label: 'Play clip',
          primary: true,
          onPressed: onPlay,
        )
      else ...[
        const ActionPill(
          icon: Icons.play_arrow_rounded,
          label: 'File missing',
          tooltip: 'The file has moved or been deleted',
          onPressed: null,
        ),
        const Text(
          'Shows text only',
          style: TextStyle(fontSize: 12, color: ColorManager.expression),
        ),
      ],
      ActionPill(
        icon: e.status == 'known' ? Icons.undo_rounded : Icons.check_rounded,
        label: e.status == 'known' ? 'Learning' : 'Mark known',
        onPressed: onToggleKnown,
      ),
      ActionPill(icon: Icons.edit_outlined, label: 'Note', onPressed: onNotes),
      ActionPill(
        icon: Icons.delete_outline_rounded,
        tooltip: 'Delete',
        onPressed: onDelete,
      ),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        border: last ? null : const Border(bottom: _line),
      ),
      child: LayoutBuilder(
        builder: (context, box) => box.maxWidth < 560
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  details,
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: actions,
                  ),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: details),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final (i, a) in actions.indexed) ...[
                        if (i > 0) const SizedBox(height: 8),
                        a,
                      ],
                    ],
                  ),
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

/// CSV or an Obsidian collection, of everything or one film. Pops with the result message.
class _ExportDialog extends StatefulWidget {
  const _ExportDialog({
    required this.model,
    required this.format,
    required this.initialFilm,
  });

  final VocabularyModel model;
  final String format; // csv | obsidian
  final String? initialFilm;

  @override
  State<_ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<_ExportDialog> {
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
      // A subfolder, so the notes don't scatter over the vault's top level.
      if (dir != null) path = '$dir${Platform.pathSeparator}Learnflex';
    }
    if (path == null || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final n = await widget.model.export(widget.format, path, mediaId: film);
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
  Widget build(BuildContext context) => AlertDialog(
    title: Text(csv ? 'Export as CSV' : 'Export as Obsidian collection'),
    content: SizedBox(
      width: 440,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Words', style: TextStyle(color: ColorManager.muted)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilterPill(
                'All vocabulary',
                on: film == null,
                onTap: () => setState(() => film = null),
              ),
              for (final f in widget.model.films)
                FilterPill(
                  '${f.title} (${f.count})',
                  on: film == f.mediaId,
                  onTap: () => setState(() => film = f.mediaId),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            csv
                ? 'One spreadsheet file. Opens in Excel, Numbers or Google Sheets.'
                : 'A note per word plus an index note, in a "Learnflex" folder inside '
                      'the folder you pick. Notes with the same name there are replaced.',
            style: const TextStyle(color: ColorManager.muted),
          ),
          if (error != null) ...[
            const SizedBox(height: 10),
            Text(error!, style: const TextStyle(color: Colors.redAccent)),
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
