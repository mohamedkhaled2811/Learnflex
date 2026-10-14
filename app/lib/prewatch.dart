import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/typography_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/widgets/glass.dart';

import 'analysis.dart';
import 'speech.dart';
import 'subtitles.dart';

/// The pre-watch screen (SPEC › Player UI): analysis progress, the quiz one card at a time,
/// the comprehension estimate, and the way out (Skip quiz, Start watching).
class PreWatch extends StatelessWidget {
  const PreWatch({
    super.key,
    required this.analysis,
    required this.cues,
    required this.onAnswer,
    required this.onStart,
    required this.onSettings,
    required this.speech,
    required this.whisperModel,
    required this.onWhisperModel,
  });

  final Analysis? analysis; // null: no subtitles to analyze
  final Speech? speech; // null until the file is known to the sidecar
  final String whisperModel;
  final ValueChanged<String> onWhisperModel;
  final List<Cue> cues;
  final void Function(Map<String, dynamic> card, bool known) onAnswer;
  final VoidCallback onStart;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    const muted = TextStyle(color: ColorManager.muted);
    final a = analysis;
    final next = a?.unanswered.firstOrNull;
    final left = a?.unanswered.length ?? 0;
    final estimate = a?.comprehension;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSize.dialogMaxWidth),
      child: GlassPanel(
        padding: const EdgeInsets.all(AppScale.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Before you watch',
              style: TextStyle(
                fontSize: AppFontSize.s22,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppScale.s4),
            if (a == null)
              _SpeechOffer(
                speech: speech,
                model: whisperModel,
                onModel: onWhisperModel,
              )
            else ...[
              if (a.preparing) ...[
                const SizedBox(height: AppScale.s8),
                LinearProgressIndicator(
                  value: a.status == 'starting' ? null : a.progress,
                  minHeight: AppScale.s3,
                ),
                const SizedBox(height: AppScale.s6),
                Text(
                  'Finding words you may not know… ${(a.progress * 100).round()}% · ${a.cards.length} cards',
                  style: muted,
                ),
              ],
              if (a.status == 'failed') ...[
                Text(
                  a.error ?? 'The analysis stopped.',
                  style: const TextStyle(color: ColorManager.error),
                ),
                Wrap(
                  spacing: AppScale.s8,
                  children: [
                    TextButton(
                      onPressed: a.start,
                      child: const Text('Try again'),
                    ),
                    if (a.error?.contains('Settings') ?? false)
                      TextButton(
                        onPressed: onSettings,
                        child: const Text('Open Settings'),
                      ),
                  ],
                ),
              ],
              if (estimate != null) ...[
                const SizedBox(height: AppScale.s10),
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(text: 'You know about '),
                      TextSpan(
                        text: '${(estimate * 100).toStringAsFixed(1)}%',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: ColorManager.progress,
                        ),
                      ),
                      const TextSpan(text: ' of the words in this film.'),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppScale.s18),
              if (next != null)
                _QuizCard(
                  card: next,
                  line: cueText(next['first_cue_idx'] as int),
                  left: left,
                  onAnswer: (known) => onAnswer(next, known),
                )
              else
                Text(
                  !a.preparing
                      ? (a.cards.isEmpty
                            ? 'No new words found.'
                            : 'All words answered.')
                      : 'Words will show up here as they are found.',
                  style: muted,
                ),
            ],
            const SizedBox(height: AppScale.s18),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (next != null)
                  TextButton(
                    onPressed: onStart,
                    child: const Text('Skip quiz'),
                  ),
                const SizedBox(width: AppScale.s8),
                FilledButton(
                  onPressed: onStart,
                  child: const Text('Start watching'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String cueText(int index) =>
      index < cues.length ? cues[index].text.replaceAll('\n', ' ') : '';
}

/// No subtitles in the target language: offer to make them from the audio.
class _SpeechOffer extends StatelessWidget {
  const _SpeechOffer({
    required this.speech,
    required this.model,
    required this.onModel,
  });

  final Speech? speech;
  final String model;
  final ValueChanged<String> onModel;

  @override
  Widget build(BuildContext context) {
    const muted = TextStyle(color: ColorManager.muted);
    final s = speech;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'This file has no subtitles in the language you are learning. '
          'Speech recognition can make them from the audio, on this computer.',
          style: muted,
        ),
        const SizedBox(height: AppScale.s14),
        if (s != null && s.running) ...[
          LinearProgressIndicator(
            value: s.step == 'download' ? null : s.progress,
            minHeight: AppScale.s3,
          ),
          const SizedBox(height: AppScale.s6),
          Row(
            children: [
              Expanded(child: Text(s.label, style: muted)),
              TextButton(onPressed: s.cancel, child: const Text('Cancel')),
            ],
          ),
        ] else
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: s?.start,
                icon: const Icon(Icons.graphic_eq_rounded, size: AppScale.s18),
                label: const Text('Make subtitles from the audio'),
              ),
              const SizedBox(width: AppScale.s12),
              DropdownButton<String>(
                value: model,
                underline: const SizedBox.shrink(),
                onChanged: (v) => v == null ? null : onModel(v),
                items: [
                  for (final (v, label) in const [
                    ('small', 'Small · fastest'),
                    ('medium', 'Medium'),
                    ('large-v3', 'Large · best, slowest'),
                  ])
                    DropdownMenuItem(value: v, child: Text(label)),
                ],
              ),
            ],
          ),
        if (s?.error case final String e)
          Padding(
            padding: const EdgeInsets.only(top: AppScale.s6),
            child: Text(e, style: const TextStyle(color: ColorManager.error)),
          ),
      ],
    );
  }
}

class _QuizCard extends StatelessWidget {
  const _QuizCard({
    required this.card,
    required this.line,
    required this.left,
    required this.onAnswer,
  });

  final Map<String, dynamic> card;
  final String line;
  final int left;
  final ValueChanged<bool> onAnswer;

  @override
  Widget build(BuildContext context) {
    final term = card['term'] as String;
    return Container(
      padding: const EdgeInsets.all(AppScale.s20),
      decoration: BoxDecoration(
        color: ColorManager.fill,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(
          color:
              (card['type'] == 'word'
                      ? ColorManager.accentSoft
                      : ColorManager.expression)
                  .withValues(alpha: .5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$left left',
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: ColorManager.muted,
              fontSize: AppFontSize.s13,
            ),
          ),
          Text(
            term.replaceAll('\n', ' '),
            style: const TextStyle(
              fontSize: AppFontSize.s30,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppScale.s10),
          Text.rich(
            highlight(line, term),
            style: const TextStyle(
              fontSize: AppFontSize.s17,
              height: AppLineHeight.base,
            ),
          ),
          const SizedBox(height: AppScale.s20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => onAnswer(false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ColorManager.text,
                    side: const BorderSide(color: ColorManager.muted),
                    padding: const EdgeInsets.symmetric(vertical: AppScale.s14),
                  ),
                  child: const Text("← I don't know  (D)"),
                ),
              ),
              const SizedBox(width: AppScale.s12),
              Expanded(
                child: FilledButton(
                  onPressed: () => onAnswer(true),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: AppScale.s14),
                  ),
                  child: const Text('I know it  (K) →'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// [line] with the first match of [term] in the accent colour (case-insensitive, any spacing).
TextSpan highlight(String line, String term) {
  final words = term.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  final m = RegExp(
    words.map(RegExp.escape).join(r'\s+'),
    caseSensitive: false,
  ).firstMatch(line);
  if (words.isEmpty || m == null) return TextSpan(text: line);
  return TextSpan(
    children: [
      TextSpan(text: line.substring(0, m.start)),
      TextSpan(
        text: m[0],
        style: const TextStyle(
          color: ColorManager.accentSoft,
          fontWeight: FontWeight.w600,
        ),
      ),
      TextSpan(text: line.substring(m.end)),
    ],
  );
}
