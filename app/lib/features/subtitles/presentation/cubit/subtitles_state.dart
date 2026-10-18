import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

/// What the line under the title has to say. It says what happened; the words it
/// is written in are the interface's, and `subtitle_labels.dart` reads them.
sealed class SubtitleStatus extends Equatable {
  const SubtitleStatus();

  @override
  List<Object?> get props => const [];
}

/// A source is being loaded.
final class SubtitleLoading extends SubtitleStatus {
  const SubtitleLoading();
}

/// The source is being read a stretch at a time, and [progress] is the share of
/// it that is behind the reader, from 0 to 1. Its lines arrive as they are read.
final class SubtitlePreparing extends SubtitleStatus {
  const SubtitlePreparing(this.progress);

  final double progress;

  @override
  List<Object?> get props => [progress];
}

/// The source loaded with [count] lines on it.
final class SubtitleLinesLoaded extends SubtitleStatus {
  const SubtitleLinesLoaded(this.count);

  final int count;

  @override
  List<Object?> get props => [count];
}

/// The source loaded, and there is nothing in it.
final class SubtitleEmpty extends SubtitleStatus {
  const SubtitleEmpty();
}

/// The load failed; [reason] is the sidecar's own message.
final class SubtitleLoadFailed extends SubtitleStatus {
  const SubtitleLoadFailed(this.reason);

  final String reason;

  @override
  List<Object?> get props => [reason];
}

/// The learner shifted the subtitles; [offset] is the new total.
final class SubtitleShifted extends SubtitleStatus {
  const SubtitleShifted(this.offset);

  final Duration offset;

  @override
  List<Object?> get props => [offset];
}

/// Speech recognition is running, and [label] is its progress line. The words are
/// its own: the transcription has already had them read in the interface language.
final class SubtitleSpeechRunning extends SubtitleStatus {
  const SubtitleSpeechRunning(this.label);

  final String label;

  @override
  List<Object?> get props => [label];
}

/// Speech recognition stopped, and [reason] is why.
final class SubtitleSpeechFailed extends SubtitleStatus {
  const SubtitleSpeechFailed(this.reason);

  final String reason;

  @override
  List<Object?> get props => [reason];
}

/// The subtitles of the file being watched: the sources the menu offers, the
/// cues of the main line and of the native one beside it, how far they run
/// ahead of the audio, and what the status line says.
class SubtitlesState extends Equatable {
  const SubtitlesState({
    this.sources = const [],
    this.source,
    this.cues = const [],
    this.sourceId,
    this.nativeSource,
    this.nativeCues = const [],
    this.offset = Duration.zero,
    this.showNative = true,
    this.blur = false,
    this.status,
  });

  /// The menu: what the sidecar found, plus the files the learner has picked.
  final List<SubtitleSource> sources;

  /// The main line, or null when the learner turned subtitles off.
  final SubtitleSource? source;
  final List<Cue> cues;

  /// The loaded source's id. Word cards refer to its cue indices, and it stays
  /// when the main line is turned off, so a card already in the panel can still
  /// be saved.
  final int? sourceId;

  /// The second line, in the learner's own language.
  final SubtitleSource? nativeSource;
  final List<Cue> nativeCues;

  /// How far the cues run ahead of the audio. The cue times themselves never
  /// change.
  final Duration offset;

  /// Whether the second line is shown at all.
  final bool showNative;

  /// Whether the text stays blurred until the pointer is over it.
  final bool blur;

  /// What the status line says, or null when there is nothing to say.
  final SubtitleStatus? status;

  SubtitlesState copyWith({
    List<SubtitleSource>? sources,
    Object? source = unset,
    List<Cue>? cues,
    Object? sourceId = unset,
    Object? nativeSource = unset,
    List<Cue>? nativeCues,
    Duration? offset,
    bool? showNative,
    bool? blur,
    Object? status = unset,
  }) => SubtitlesState(
    sources: sources ?? this.sources,
    source: identical(source, unset) ? this.source : source as SubtitleSource?,
    cues: cues ?? this.cues,
    sourceId: identical(sourceId, unset) ? this.sourceId : sourceId as int?,
    nativeSource: identical(nativeSource, unset)
        ? this.nativeSource
        : nativeSource as SubtitleSource?,
    nativeCues: nativeCues ?? this.nativeCues,
    offset: offset ?? this.offset,
    showNative: showNative ?? this.showNative,
    blur: blur ?? this.blur,
    status: identical(status, unset) ? this.status : status as SubtitleStatus?,
  );

  @override
  List<Object?> get props => [
    sources,
    source,
    cues,
    sourceId,
    nativeSource,
    nativeCues,
    offset,
    showNative,
    blur,
    status,
  ];
}
