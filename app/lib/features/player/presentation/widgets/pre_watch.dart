import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';
import 'package:learnflex/features/player/presentation/widgets/pre_watch_tracks.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/entities/transcription.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_cubit.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_state.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/transcription_cubit.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/transcription_state.dart';
import 'package:learnflex/features/subtitles/presentation/subtitle_labels.dart';
import 'package:learnflex/features/word_cards/domain/entities/deck.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';
import 'package:learnflex/features/word_cards/presentation/cubit/deck_cubit.dart';
import 'package:learnflex/features/word_cards/presentation/cubit/deck_state.dart';

/// The pre-watch screen (SPEC › Player UI): analysis progress, the quiz one card at a time,
/// the comprehension estimate, and the way out (Skip quiz, Start watching).
///
/// Reads the deck and the transcription from context when the screen has them:
/// both belong to the one file that is open, and the player provides them while
/// this is on screen.
class PreWatch extends StatelessWidget {
  const PreWatch({
    super.key,
    required this.cues,
    required this.discovering,
    required this.player,
    required this.targetLang,
    required this.nativeLang,
    required this.onRetrySubtitles,
    required this.onSource,
    required this.onAnswer,
    required this.onStart,
    required this.onSettings,
    required this.onRestartAnalysis,
    required this.onStartTranscription,
    required this.onCancelTranscription,
    required this.whisperModel,
    required this.onWhisperModel,
  });

  final List<Cue> cues;

  /// The sidecar has not answered for this file yet, so its tracks are not known.
  final bool discovering;

  /// The engine, for the audio track the learner picks here.
  final VideoPlayerRepository player;
  final String targetLang;
  final String nativeLang;

  /// Asks for the chosen track again after reading it failed.
  final VoidCallback onRetrySubtitles;

  /// The subtitle track picked here becomes the main line, the same as in the
  /// tracks menu while the film plays.
  final ValueChanged<SubtitleSource> onSource;

  final void Function(WordCard card, bool known) onAnswer;
  final VoidCallback onStart;
  final VoidCallback onSettings;

  /// Starts the analysis again after it stopped badly.
  final VoidCallback onRestartAnalysis;

  final VoidCallback onStartTranscription;
  final VoidCallback onCancelTranscription;

  final String whisperModel;
  final ValueChanged<String> onWhisperModel;

  @override
  Widget build(BuildContext context) {
    final deck = context.watch<DeckCubit?>()?.state;
    final transcription = context.watch<TranscriptionCubit?>()?.state;
    final subtitles = context.watch<SubtitlesCubit>().state;
    return _body(context, deck, transcription, subtitles);
  }

  Widget _body(
    BuildContext context,
    DeckState? deck,
    TranscriptionState? transcription,
    SubtitlesState subtitles,
  ) {
    final a = deck;
    final next = a?.unanswered.firstOrNull;
    final left = a?.unanswered.length ?? 0;
    final estimate = a?.comprehensionEstimate;
    final status = subtitles.status;
    final preparing = status is SubtitleLoading || status is SubtitlePreparing;
    // Nothing read yet that could be read: no track in the film at all, or the
    // chosen one turned out to have no lines in it.
    final noWords =
        status is SubtitleEmpty ||
        subtitles.sources.every((s) => s.isImageBased);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSize.dialogMaxWidth),
      child: GlassPanel(
        padding: const EdgeInsets.all(AppScale.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.l10n.beforeYouWatch,
              style: AppTextStyles.semiBold(size: AppFontSize.s22),
            ),
            const SizedBox(height: AppScale.s4),
            // A film with more than one line or more than one track of sound is
            // asked about here, before the analysis of it starts.
            PreWatchTracks(
              player: player,
              sources: subtitles.sources,
              source: subtitles.source,
              onSource: onSource,
              targetLang: targetLang,
              nativeLang: nativeLang,
            ),
            // A film's subtitles are read a stretch at a time: this says how far
            // the read has come until the lines cover the playhead, after which
            // the learner can start watching.
            if (a == null && (discovering || preparing)) ...[
              const SizedBox(height: AppScale.s8),
              LinearProgressIndicator(
                value: status is SubtitlePreparing ? status.progress : null,
                minHeight: AppScale.s3,
              ),
              const SizedBox(height: AppScale.s6),
              Text(
                status == null
                    ? context.l10n.loadingSubtitles
                    : subtitleStatusLine(context.l10n, status),
                style: AppTextStyles.muted,
              ),
            ] else if (a == null && status is SubtitleLoadFailed) ...[
              Text(
                subtitleStatusLine(context.l10n, status),
                style: AppTextStyles.error,
              ),
              TextButton(
                onPressed: onRetrySubtitles,
                child: Text(context.l10n.tryAgain),
              ),
            ] else if (a == null && noWords)
              _SpeechOffer(
                transcription: transcription,
                model: whisperModel,
                onModel: onWhisperModel,
                onStart: onStartTranscription,
                onCancel: onCancelTranscription,
              )
            else if (a == null)
              // The lines are ready and the analysis of them is about to start.
              Text(context.l10n.wordsShowUpHere, style: AppTextStyles.muted)
            else ...[
              if (a.preparing) ...[
                const SizedBox(height: AppScale.s8),
                LinearProgressIndicator(
                  value: a.status == DeckStatus.starting ? null : a.progress,
                  minHeight: AppScale.s3,
                ),
                const SizedBox(height: AppScale.s6),
                Text(
                  context.l10n.findingWords(
                    (a.progress * 100).round(),
                    context.l10n.cards(a.cards.length),
                  ),
                  style: AppTextStyles.muted,
                ),
              ],
              if (a.status == DeckStatus.failed) ...[
                Text(
                  a.error ?? context.l10n.analysisStopped,
                  style: AppTextStyles.error,
                ),
                Wrap(
                  spacing: AppScale.s8,
                  children: [
                    TextButton(
                      onPressed: onRestartAnalysis,
                      child: Text(context.l10n.tryAgain),
                    ),
                    if (a.error?.contains('Settings') ?? false)
                      TextButton(
                        onPressed: onSettings,
                        child: Text(context.l10n.openSettings),
                      ),
                  ],
                ),
              ],
              if (estimate != null) ...[
                const SizedBox(height: AppScale.s10),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: context.l10n.youKnowAboutPrefix),
                      TextSpan(
                        text: '${(estimate * 100).toStringAsFixed(1)}%',
                        style: AppTextStyles.semiBold(
                          color: ColorManager.progress,
                        ),
                      ),
                      TextSpan(text: context.l10n.youKnowAboutSuffix),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppScale.s18),
              if (next != null)
                _QuizCard(
                  card: next,
                  line: cueText(next.firstCueIndex),
                  left: left,
                  onAnswer: (known) => onAnswer(next, known),
                )
              else
                Text(
                  !a.preparing
                      ? (a.cards.isEmpty
                            ? context.l10n.noNewWords
                            : context.l10n.allWordsAnswered)
                      : context.l10n.wordsShowUpHere,
                  style: AppTextStyles.muted,
                ),
            ],
            const SizedBox(height: AppScale.s18),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (next != null)
                  TextButton(
                    onPressed: onStart,
                    child: Text(context.l10n.skipQuiz),
                  ),
                const SizedBox(width: AppScale.s8),
                FilledButton(
                  onPressed: onStart,
                  child: Text(context.l10n.startWatching),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// The text of line [index], or nothing for a line the loaded cues do not
  /// have — a card the deck numbers by a line this source has no cues for.
  String cueText(int? index) => index != null && index < cues.length
      ? cues[index].text.replaceAll('\n', ' ')
      : '';
}

/// No subtitles in the target language: offer to make them from the audio.
class _SpeechOffer extends StatelessWidget {
  const _SpeechOffer({
    required this.transcription,
    required this.model,
    required this.onModel,
    required this.onStart,
    required this.onCancel,
  });

  /// Null until the file is known to the sidecar; then it is the recognition's
  /// own state.
  final TranscriptionState? transcription;

  final String model;
  final ValueChanged<String> onModel;
  final VoidCallback onStart;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final s = transcription;
    final failure = s == null ? null : transcriptionFailure(context.l10n, s);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.l10n.noSubtitlesInLanguage, style: AppTextStyles.muted),
        const SizedBox(height: AppScale.s14),
        if (s != null && s.running) ...[
          LinearProgressIndicator(
            value: s.step == TranscriptionStep.download ? null : s.progress,
            minHeight: AppScale.s3,
          ),
          const SizedBox(height: AppScale.s6),
          Row(
            children: [
              Expanded(
                child: Text(
                  transcriptionLabel(context.l10n, s),
                  style: AppTextStyles.muted,
                ),
              ),
              TextButton(onPressed: onCancel, child: Text(context.l10n.cancel)),
            ],
          ),
        ] else
          Wrap(
            spacing: AppScale.s12,
            runSpacing: AppScale.s6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: s == null ? null : onStart,
                icon: const Icon(AppIcons.graphicEq, size: AppScale.s18),
                label: Text(context.l10n.makeSubtitles),
              ),
              DropdownButton<String>(
                value: model,
                underline: const SizedBox.shrink(),
                onChanged: (v) => v == null ? null : onModel(v),
                items: [
                  for (final (v, label) in [
                    ('small', context.l10n.modelSmall),
                    ('medium', context.l10n.modelMedium),
                    ('large-v3', context.l10n.modelLarge),
                  ])
                    DropdownMenuItem(value: v, child: Text(label)),
                ],
              ),
            ],
          ),
        if (failure != null)
          Padding(
            padding: const EdgeInsets.only(top: AppScale.s6),
            child: Text(failure, style: AppTextStyles.error),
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

  final WordCard card;
  final String line;
  final int left;
  final ValueChanged<bool> onAnswer;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppScale.s20),
      decoration: BoxDecoration(
        color: ColorManager.fill,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: AppBorders.around(
          (card.expression ? ColorManager.expression : ColorManager.accentSoft)
              .withValues(alpha: .5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.l10n.leftInQuiz(left),
            textAlign: TextAlign.end,
            style: AppTextStyles.mutedAt(AppFontSize.s13),
          ),
          Text(
            card.term.replaceAll('\n', ' '),
            style: AppTextStyles.semiBold(size: AppFontSize.s30),
          ),
          const SizedBox(height: AppScale.s10),
          Text.rich(
            highlight(line, card.term),
            style: AppTextStyles.sized(
              AppFontSize.s17,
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
                    side: AppBorders.quiet,
                    padding: const EdgeInsets.symmetric(vertical: AppScale.s14),
                  ),
                  child: Text(context.l10n.dontKnow),
                ),
              ),
              const SizedBox(width: AppScale.s12),
              Expanded(
                child: FilledButton(
                  onPressed: () => onAnswer(true),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: AppScale.s14),
                  ),
                  child: Text(context.l10n.knowIt),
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
        style: AppTextStyles.semiBold(color: ColorManager.accentSoft),
      ),
      TextSpan(text: line.substring(m.end)),
    ],
  );
}
