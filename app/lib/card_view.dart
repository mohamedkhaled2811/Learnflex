import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/typography_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/format/clock.dart';

import 'subtitles.dart';

/// A word card in the panel: loading, failed, or the card from the card pass.
/// Native-language fields (translation, meaning, explanation) are right to left.
class WordCard extends StatelessWidget {
  const WordCard({
    super.key,
    required this.cue,
    required this.word,
    required this.card,
    required this.error,
    required this.nativeRtl,
    required this.onReplay,
    required this.onRetry,
    required this.onAskMore,
    this.onKnown,
    this.onSave,
    this.saved = false,
  });

  final Cue cue;
  final String word;
  final Map<String, dynamic>? card;
  final String? error;
  final bool nativeRtl;
  final VoidCallback onReplay;
  final VoidCallback onRetry;
  final VoidCallback onAskMore;
  final VoidCallback? onKnown; // "I know this": marks the lemma known
  final VoidCallback? onSave; // adds the card to the vocabulary
  final bool saved;

  @override
  Widget build(BuildContext context) {
    final c = card;
    const muted = TextStyle(color: ColorManager.muted);
    final native = AppText.arabic.copyWith(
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
        border: Border.all(
          color: ColorManager.accentSoft.withValues(alpha: .5),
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
                  c?['term'] as String? ?? word,
                  style: const TextStyle(
                    fontSize: AppFontSize.s24,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (c?['ipa'] case final String ipa when ipa.isNotEmpty) ...[
                const SizedBox(width: AppScale.s10),
                Text(ipa, style: muted),
              ],
            ],
          ),
          if (c != null)
            Padding(
              padding: const EdgeInsets.only(top: AppScale.s6),
              child: Wrap(
                spacing: AppScale.s6,
                children: [
                  for (final tag in [c['type'], c['register'], c['difficulty']])
                    if (tag is String && tag != 'neutral' && tag != 'word')
                      _Tag(tag.replaceAll('_', ' ')),
                ],
              ),
            ),
          if (error != null) ...[
            const SizedBox(height: AppScale.s10),
            Text(error!, style: const TextStyle(color: ColorManager.error)),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: onRetry,
                child: const Text('Try again'),
              ),
            ),
          ] else if (c == null) ...[
            const SizedBox(height: AppScale.s12),
            const LinearProgressIndicator(minHeight: AppScale.s2),
            const SizedBox(height: AppScale.s8),
            Text('Making a card for “$word”…', style: muted),
          ] else ...[
            nativeText(
              c['translation'] as String?,
              style: native.copyWith(
                fontSize: AppFontSize.s22,
                color: ColorManager.translation,
              ),
            ),
            nativeText(c['meaning_in_context'] as String?),
            nativeText(
              c['explanation'] as String?,
              style: native.copyWith(color: ColorManager.muted),
            ),
            if (c['example'] case final String ex when ex.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppScale.s10),
                child: Text(
                  '“$ex”',
                  style: const TextStyle(fontStyle: FontStyle.italic),
                ),
              ),
          ],
          const SizedBox(height: AppScale.s10),
          Text(
            '${clock(cue.start)} · ${cue.text.replaceAll('\n', ' ')}',
            style: muted,
          ),
          Wrap(
            children: [
              TextButton.icon(
                onPressed: onReplay,
                icon: const Icon(Icons.replay_rounded, size: AppScale.s18),
                label: const Text('Replay line'),
              ),
              TextButton.icon(
                onPressed: onAskMore,
                icon: const Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: AppScale.s18,
                ),
                label: const Text('Ask more'),
              ),
              if (onSave != null)
                TextButton.icon(
                  onPressed: saved ? null : onSave,
                  icon: Icon(
                    saved
                        ? Icons.bookmark_added_rounded
                        : Icons.bookmark_add_outlined,
                    size: AppScale.s18,
                  ),
                  label: Text(saved ? 'Saved' : 'Save'),
                ),
              if (onKnown != null)
                TextButton.icon(
                  onPressed: onKnown,
                  icon: const Icon(Icons.check_rounded, size: AppScale.s18),
                  label: const Text('I know this'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppScale.s8,
      vertical: AppScale.s2,
    ),
    decoration: BoxDecoration(
      color: ColorManager.expression.withValues(alpha: .15),
      borderRadius: BorderRadius.circular(AppRadii.pill),
    ),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: AppFontSize.s12,
        color: ColorManager.expression,
      ),
    ),
  );
}
