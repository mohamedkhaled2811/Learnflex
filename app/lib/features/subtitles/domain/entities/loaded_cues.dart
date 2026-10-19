import 'package:equatable/equatable.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';

class LoadedCues extends Equatable {
  const LoadedCues({this.sourceId, required this.cues});

  final int? sourceId;
  final List<Cue> cues;

  @override
  List<Object?> get props => [sourceId, cues];
}
