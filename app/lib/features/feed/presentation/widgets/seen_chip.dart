import 'package:flutter/material.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/format/clock.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/feed/domain/entities/feed_entry.dart';

/// A word heard again in a later line: a chip saying where and when, which
/// replays the line it was heard in.
class SeenChip extends StatelessWidget {
  const SeenChip({super.key, required this.entry, required this.onReplay});

  final SeenEntry entry;
  final VoidCallback onReplay;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: ActionChip(
      avatar: const Icon(
        AppIcons.history,
        size: AppScale.s16,
        color: ColorManager.muted,
      ),
      label: Text(
        context.l10n.seenAgain(
          entry.term.replaceAll('\n', ' '),
          clock(entry.cue.start),
        ),
        style: AppTextStyles.sized(AppFontSize.s13, color: ColorManager.text),
      ),
      tooltip: context.l10n.replayLine,
      onPressed: onReplay,
      backgroundColor: ColorManager.fill,
      side: AppBorders.stroke(ColorManager.accentSoft.withValues(alpha: .4)),
      shape: AppBorders.stadium,
    ),
  );
}
