import 'package:equatable/equatable.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

/// What a transcription is doing: fetching a model the first time a size is
/// used, or recognizing speech after it.
enum TranscriptionStep {
  download,
  recognize;

  /// A step the sidecar does not name is read as [recognize] — the work itself,
  /// which is what every step after the first fetch is.
  static TranscriptionStep fromWire(String? wire) => switch (wire) {
    'download' => TranscriptionStep.download,
    _ => TranscriptionStep.recognize,
  };

  /// The name the sidecar sends this step under.
  String get wire => name;
}

/// A transcription that has been started — or that had already finished before
/// this film was opened again.
class TranscriptionStarted extends Equatable {
  const TranscriptionStarted({required this.done, this.source});

  /// Whether the recognition is already complete, which is the one case where
  /// the track comes back with the start rather than on the stream.
  final bool done;

  final SubtitleSource? source;

  @override
  List<Object?> get props => [done, source];
}

/// One line of a transcription's stream, which says what kind of thing it is.
///
/// The four kinds are told apart by what is on the line: progress while a step
/// runs, a track when it finishes, a reason when it cannot, and nothing when it
/// was cancelled or was never running.
sealed class TranscriptionEvent extends Equatable {
  const TranscriptionEvent();
}

/// A step is running.
final class TranscriptionProgress extends TranscriptionEvent {
  const TranscriptionProgress({
    required this.step,
    required this.progress,
    this.secondsLeft,
  });

  final TranscriptionStep step;
  final double progress;

  /// Null when the step cannot say — there is no estimate for a download.
  final int? secondsLeft;

  @override
  List<Object?> get props => [step, progress, secondsLeft];
}

/// The recognition finished and made [source].
final class TranscriptionSucceeded extends TranscriptionEvent {
  const TranscriptionSucceeded(this.source);

  /// Null only if the sidecar said it was done without saying which track,
  /// which it does not do; reading it as "finished, nothing to load" beats
  /// failing on the cast.
  final SubtitleSource? source;

  @override
  List<Object?> get props => [source];
}

/// The recognition could not finish.
final class TranscriptionFailed extends TranscriptionEvent {
  const TranscriptionFailed(this.error);

  /// Null when the sidecar failed without saying why.
  final String? error;

  @override
  List<Object?> get props => [error];
}

/// Nothing is running for this file.
final class TranscriptionStopped extends TranscriptionEvent {
  const TranscriptionStopped();

  @override
  List<Object?> get props => [];
}
