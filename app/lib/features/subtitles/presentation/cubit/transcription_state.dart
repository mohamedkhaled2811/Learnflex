import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/entities/transcription.dart';

/// One film's speech-recognition subtitles: how far along it is, and the track
/// it made when it finished.
///
/// The copy is not here: the offer that draws this has a `BuildContext` to read
/// it from, so `subtitle_labels.dart` says what this reads.
class TranscriptionState extends Equatable {
  const TranscriptionState({
    this.running = false,
    this.step = TranscriptionStep.recognize,
    this.progress = 0,
    this.secondsLeft,
    this.error,
    this.source,
    this.failed = false,
    this.finished = false,
  });

  final bool running;
  final TranscriptionStep step;

  /// How far the running step has got, 0 to 1.
  final double progress;

  /// Null when the step cannot say — there is no estimate for a download.
  final int? secondsLeft;

  /// Why it could not finish. Null when it could, and when it failed without
  /// saying why.
  final String? error;

  /// The track the recognition made, once it has. It stays: the offer goes back
  /// to its buttons once a track exists to load.
  final SubtitleSource? source;

  /// Whether it stopped badly, which is told apart from being cancelled or
  /// finding nothing to run. A failure says [error] when the sidecar said why.
  final bool failed;

  /// Whether it finished and put its track in [source]. A later [running] run
  /// begins again, so this is about the run that ended.
  final bool finished;

  TranscriptionState copyWith({
    bool? running,
    TranscriptionStep? step,
    double? progress,
    Object? secondsLeft = unset,
    Object? error = unset,
    Object? source = unset,
    bool? failed,
    bool? finished,
  }) => TranscriptionState(
    running: running ?? this.running,
    step: step ?? this.step,
    progress: progress ?? this.progress,
    secondsLeft: identical(secondsLeft, unset)
        ? this.secondsLeft
        : secondsLeft as int?,
    error: identical(error, unset) ? this.error : error as String?,
    source: identical(source, unset) ? this.source : source as SubtitleSource?,
    failed: failed ?? this.failed,
    finished: finished ?? this.finished,
  );

  @override
  List<Object?> get props => [
    running,
    step,
    progress,
    secondsLeft,
    error,
    source,
    failed,
    finished,
  ];
}
