import 'package:equatable/equatable.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';

/// A batch of cues and read progress from one subtitle source.
class SubtitleLoadUpdate extends Equatable {
  const SubtitleLoadUpdate({
    this.sourceId,
    required this.cues,
    required this.isComplete,
    required this.progress,
    this.readThrough,
  });

  final int? sourceId;
  final List<Cue> cues;
  final bool isComplete;
  final double progress;
  final Duration? readThrough;

  @override
  List<Object?> get props => [
    sourceId,
    cues,
    isComplete,
    progress,
    readThrough,
  ];
}
