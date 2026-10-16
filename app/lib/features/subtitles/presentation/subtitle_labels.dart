import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_state.dart';

/// The line under the title, in the interface language, or an empty string when
/// there is nothing to say.
///
/// [SubtitleStatus] says what happened; this says what to write about it. The
/// cubit has no `BuildContext` to read the words from, and the one string that
/// comes in already written — speech recognition's progress line — comes in as
/// a string because `Speech` reads its own words the same way.
String subtitleStatusLine(AppLocalizations l10n, SubtitleStatus? status) =>
    switch (status) {
      null => '',
      SubtitleLoading() => l10n.loadingSubtitles,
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
