import 'package:equatable/equatable.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';

/// What loading a source answers: the sidecar's id for it — word cards refer to
/// its cue indices — and the cues themselves.
class LoadedCues extends Equatable {
  const LoadedCues({required this.sourceId, required this.cues});

  final int sourceId;
  final List<Cue> cues;

  @override
  List<Object?> get props => [sourceId, cues];
}
