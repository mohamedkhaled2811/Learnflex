import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/clip_view.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';

/// A small glass popup with the saved word's clip.
Future<void> showClipDialog(BuildContext context, VocabEntry entry) =>
    showDialog(
      context: context,
      barrierColor: ColorManager.scrimBarrier,
      builder: (context) => Dialog(
        backgroundColor: ColorManager.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppScale.s640),
          child: GlassPanel(
            padding: const EdgeInsets.all(AppScale.s18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.term,
                        style: AppTextStyles.semiBold(size: AppFontSize.s18),
                      ),
                    ),
                    CtlButton(
                      label: context.l10n.close,
                      onPressed: () => Navigator.pop(context),
                      child: const Icon(
                        AppIcons.close,
                        size: AppScale.s18,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppScale.s10),
                ClipView(
                  path: entry.mediaPath ?? '',
                  from: entry.clipFrom,
                  to: entry.clipTo,
                  playable: entry.canPlay,
                  sentence: entry.sentence,
                  term: entry.term,
                ),
              ],
            ),
          ),
        ),
      ),
    );
