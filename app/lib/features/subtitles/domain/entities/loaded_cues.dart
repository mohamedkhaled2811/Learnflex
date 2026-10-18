import 'package:equatable/equatable.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';

/// What loading a source answers: the sidecar's id for it — word cards refer to
/// its cue indices — and the cues themselves.
///
/// A track inside the film is read a stretch of the film at a time, so an answer
/// can come before there is an id or an end: [ready] is false while the sidecar
/// is still reading it, and [cues] is then the part it has read so far.
class LoadedCues extends Equatable {
  const LoadedCues({
    this.sourceId,
    required this.cues,
    this.ready = true,
    this.progress = 1,
  });

  /// The sidecar's id for the source, or null while it is still being read.
  final int? sourceId;

  final List<Cue> cues;

  /// Every line of the track is read and stored.
  final bool ready;

  /// The share of the film that has been read, from 0 to 1.
  final double progress;

  @override
  List<Object?> get props => [sourceId, cues, ready, progress];
}
