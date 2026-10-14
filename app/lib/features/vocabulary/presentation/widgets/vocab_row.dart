import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/format/clock.dart';
import 'package:learnflex/core/strings/translations.dart';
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
    final dir = nativeRtl ? TextDirection.rtl : TextDirection.ltr;
    final (kindFg, kindBg) = kindColors(e.kind);
    final (statusFg, statusBg) = statusColors(e.status);
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppScale.s10,
          runSpacing: AppScale.s4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(e.term, style: AppTextStyles.semiBold(size: AppFontSize.s18)),
            if (e.ipa case final String ipa when ipa.isNotEmpty)
              Text(ipa, style: AppTextStyles.mutedAt(AppFontSize.s13_5)),
            Tag(kindLabel(e.kind), color: kindFg, fill: kindBg),
            Tag(e.status, color: statusFg, fill: statusBg),
          ],
        ),
        const SizedBox(height: AppScale.s6),
        Text(
          e.translation,
          textDirection: dir,
          style: AppTextStyles.arabic.copyWith(
            fontSize: AppFontSize.s17,
            color: ColorManager.translation,
          ),
        ),
        if (e.explanation.isNotEmpty) ...[
          const SizedBox(height: AppScale.s6),
          Text(
            e.explanation,
            textDirection: dir,
            style: AppTextStyles.arabic.copyWith(
              fontSize: AppFontSize.s14_5,
              color: ColorManager.muted,
            ),
          ),
        ],
        const SizedBox(height: AppScale.s6),
        Container(
          padding: const EdgeInsetsDirectional.only(start: AppScale.s12),
          decoration: const BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(
                color: ColorManager.glassBorder,
                width: AppScale.s2,
              ),
            ),
          ),
          child: HighlightedLine(
            sentence: '"${e.sentence}"',
            term: e.term,
            style: AppTextStyles.italic.copyWith(fontSize: AppFontSize.s14_5),
          ),
        ),
        const SizedBox(height: AppScale.s6),
        Text(
          [
            e.mediaTitle ?? tr(AppStrings.unknownFilm),
            if (e.start != null) clock(e.start!),
            tr(AppStrings.savedOn, values: {'date': savedOn(e.savedAt)}),
          ].join(' · '),
          style: AppTextStyles.readout(size: AppFontSize.s13),
        ),
        if (e.notes case final String notes when notes.isNotEmpty) ...[
          const SizedBox(height: AppScale.s6),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppScale.s10,
              vertical: AppScale.s6,
            ),
            decoration: BoxDecoration(
              color: ColorManager.fillFaint,
              borderRadius: BorderRadius.circular(AppRadii.note),
            ),
            child: Text(
              tr(AppStrings.noteLine, values: {'notes': notes}),
              style: AppTextStyles.sized(AppFontSize.s13),
            ),
          ),
        ],
      ],
    );
    final actions = [
      if (e.canPlay)
        ActionPill(
          icon: Icons.play_arrow_rounded,
          label: tr(AppStrings.playClip),
          primary: true,
          onPressed: onPlay,
        )
      else ...[
        ActionPill(
          icon: Icons.play_arrow_rounded,
          label: tr(AppStrings.fileMissing),
          tooltip: tr(AppStrings.fileMoved),
          onPressed: null,
        ),
        Text(
          tr(AppStrings.textOnly),
          style: AppTextStyles.sized(
            AppFontSize.s12,
            color: ColorManager.expression,
          ),
        ),
      ],
      ActionPill(
        icon: e.status == 'known' ? Icons.undo_rounded : Icons.check_rounded,
        label: tr(
          e.status == 'known'
              ? AppStrings.statusLearning
              : AppStrings.markKnown,
        ),
        onPressed: onToggleKnown,
      ),
      ActionPill(
        icon: Icons.edit_outlined,
        label: tr(AppStrings.note),
        onPressed: onNotes,
      ),
      ActionPill(
        icon: Icons.delete_outline_rounded,
        tooltip: tr(AppStrings.delete),
        onPressed: onDelete,
      ),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppScale.s20,
        vertical: AppScale.s18,
      ),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: ColorManager.glassBorder)),
      ),
      child: LayoutBuilder(
        builder: (context, box) => box.maxWidth < AppSize.breakpoint
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  details,
                  const SizedBox(height: AppScale.s10),
                  Wrap(
                    spacing: AppScale.s8,
                    runSpacing: AppScale.s8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: actions,
                  ),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: details),
                  const SizedBox(width: AppScale.s16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final (i, a) in actions.indexed) ...[
                        if (i > 0) const SizedBox(height: AppScale.s8),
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
