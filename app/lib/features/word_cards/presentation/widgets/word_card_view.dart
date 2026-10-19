import 'package:flutter/material.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/format/clock.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';
import 'package:learnflex/features/word_cards/presentation/widgets/card_tag.dart';

/// A word card in the panel: loading, failed, or the card itself.
/// Native-language fields (translation, meaning, explanation) are right to left.
class WordCardView extends StatelessWidget {
  const WordCardView({
    super.key,
    required this.cue,
    required this.word,
    required this.card,
    required this.error,
    required this.nativeRtl,
    required this.onReplay,
    required this.onRetry,
    required this.onAskMore,
    this.onAskAgain,
    this.onKnown,
    this.onSave,
    this.saved = false,
  });

  final Cue cue;

  /// The term as it was written in [cue], which is what the card is made for.
  /// It stands in for the card's own term while the card is still being made.
  final String word;

  final WordCard? card;
  final String? error;
  final bool nativeRtl;
  final VoidCallback onReplay;
  final VoidCallback onRetry;
  final VoidCallback onAskMore;
  final VoidCallback? onAskAgain; // the translation was not clear: make another
  final VoidCallback? onKnown; // "I know this": marks the lemma known
  final VoidCallback? onSave; // adds the card to the vocabulary
  final bool saved;

  @override
  Widget build(BuildContext context) {
    final c = card;
    final native = AppTextStyles.arabic.copyWith(
      fontSize: AppFontSize.s17,
      height: AppLineHeight.relaxed,
    );
    final dir = nativeRtl ? TextDirection.rtl : TextDirection.ltr;
    Widget nativeText(String? text, {TextStyle? style}) =>
        text == null || text.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: AppScale.s6),
            child: Text(text, textDirection: dir, style: style ?? native),
          );

    return Container(
      padding: const EdgeInsets.all(AppScale.s16),
      decoration: BoxDecoration(
        color: ColorManager.fill,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: AppBorders.around(
          ColorManager.accentSoft.withValues(alpha: .5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  c?.term ?? word,
                  style: AppTextStyles.semiBold(size: AppFontSize.s24),
                ),
              ),
              if (c?.ipa case final String ipa when ipa.isNotEmpty) ...[
                const SizedBox(width: AppScale.s10),
                Text(ipa, style: AppTextStyles.muted),
              ],
            ],
          ),
          if (c != null)
            Padding(
              padding: const EdgeInsets.only(top: AppScale.s6),
              child: Wrap(
                spacing: AppScale.s6,
                children: [for (final tag in c.tags) CardTag(tag)],
              ),
            ),
          if (error != null) ...[
            const SizedBox(height: AppScale.s10),
            Text(error!, style: AppTextStyles.error),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: onRetry,
                child: Text(context.l10n.tryAgain),
              ),
            ),
          ] else if (c == null) ...[
            const SizedBox(height: AppScale.s12),
            const LinearProgressIndicator(minHeight: AppScale.s2),
            const SizedBox(height: AppScale.s8),
            Text(context.l10n.makingCard(word), style: AppTextStyles.muted),
          ] else ...[
            nativeText(
              c.translation,
              style: native.copyWith(
                fontSize: AppFontSize.s22,
                color: ColorManager.translation,
              ),
            ),
            nativeText(c.meaningInContext),
            nativeText(
              c.explanation,
              style: native.copyWith(color: ColorManager.muted),
            ),
            if (c.example case final String ex when ex.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppScale.s10),
                child: Text('“$ex”', style: AppTextStyles.italic),
              ),
          ],
          const SizedBox(height: AppScale.s10),
          Text(
            '${clock(cue.start)} · ${cue.text.replaceAll('\n', ' ')}',
            style: AppTextStyles.muted,
          ),
          Wrap(
            children: [
              TextButton.icon(
                onPressed: onReplay,
                icon: const Icon(AppIcons.replay, size: AppScale.s18),
                label: Text(context.l10n.replayLine),
              ),
              TextButton.icon(
                onPressed: onAskMore,
                icon: const Icon(AppIcons.chat, size: AppScale.s18),
                label: Text(context.l10n.askMore),
              ),
              if (onAskAgain != null)
                TextButton.icon(
                  onPressed: onAskAgain,
                  icon: const Icon(AppIcons.translate, size: AppScale.s18),
                  label: Text(context.l10n.clearerTranslation),
                ),
              if (onSave != null)
                TextButton.icon(
                  onPressed: saved ? null : onSave,
                  icon: Icon(
                    saved ? AppIcons.bookmarkAdded : AppIcons.bookmarkAdd,
                    size: AppScale.s18,
                  ),
                  label: Text(saved ? context.l10n.saved : context.l10n.save),
                ),
              if (onKnown != null)
                TextButton.icon(
                  onPressed: onKnown,
                  icon: const Icon(AppIcons.checkRounded, size: AppScale.s18),
                  label: Text(context.l10n.iKnowThis),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
