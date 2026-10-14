import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/typography_manager.dart';
import 'package:learnflex/core/format/clock.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/core/widgets/highlighted_line.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';
import 'package:learnflex/features/vocabulary/presentation/vocabulary_labels.dart';

/// One saved word: the word and its tags, the translation and explanation, the
/// line it came from, where it came from, and its actions.
class VocabRow extends StatelessWidget {
  const VocabRow({
    super.key,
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
            style: AppText.arabic.copyWith(
              fontSize: 14.5,
              color: ColorManager.muted,
            ),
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
            'saved ${savedOn(e.savedAt)}',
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
        border: last
            ? null
            : const Border(bottom: BorderSide(color: ColorManager.glassBorder)),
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
