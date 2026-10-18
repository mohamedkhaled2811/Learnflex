import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/subtitles/domain/entities/transcription.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_state.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/transcription_state.dart';

/// The line under the title, in the interface language, or an empty string when
/// there is nothing to say.
///
/// [SubtitleStatus] says what happened; this says what to write about it. The
/// cubit has no `BuildContext` to read the words from, and the one string that
/// comes in already written — speech recognition's progress line — comes in as
/// a string because [transcriptionLabel] reads its own words the same way.
String subtitleStatusLine(AppLocalizations l10n, SubtitleStatus? status) =>
    switch (status) {
      null => '',
      SubtitleLoading() => l10n.loadingSubtitles,
      SubtitlePreparing(progress: final progress) => l10n.preparingSubtitles(
        (progress * 100).round(),
      ),
      SubtitleLinesLoaded(count: final count) => l10n.subtitleLines(count),
      SubtitleEmpty() => l10n.noSubtitleLines,
      SubtitleLoadFailed(reason: final reason) => l10n.couldntLoadSubtitles(
        reason,
      ),
      SubtitleShifted(offset: final offset) => l10n.subtitleOffset(
        '${offset.inMilliseconds > 0 ? '+' : ''}${offset.inMilliseconds}',
      ),
      SubtitleSpeechRunning(label: final label) => label,
      SubtitleSpeechFailed(reason: final reason) => l10n.speechError(reason),
    };

/// The line to show when the recognition could not finish, or null when it was
/// stopped rather than failing. A failure with no reason of its own gets the
/// generic one.
String? transcriptionFailure(AppLocalizations l10n, TranscriptionState state) =>
    state.failed ? (state.error ?? l10n.speechRecognitionFailed) : null;

/// What the speech-recognition offer says it is doing, in the interface's
/// language. A download has no estimate to give, so it says only what it is.
String transcriptionLabel(AppLocalizations l10n, TranscriptionState state) {
  if (state.step == TranscriptionStep.download) return l10n.speechDownloading;
  final left = state.secondsLeft;
  final remaining = left == null
      ? ''
      : left < 60
      ? l10n.speechAlmostDone
      : l10n.speechMinutesLeft((left / 60).round());
  return l10n.speechRecognizing((state.progress * 100).round(), remaining);
}
