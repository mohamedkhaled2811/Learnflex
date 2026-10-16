import 'package:equatable/equatable.dart';
import 'package:learnflex/features/player/domain/entities/player_track.dart';

/// What playback is doing, as the engine reports it.
///
/// Position is deliberately not one of these. It changes many times a second,
/// and a widget that draws it reads `VideoPlayerRepository.position` instead,
/// so a tick costs one small widget rather than every listener of the session.
class PlaybackSnapshot extends Equatable {
  const PlaybackSnapshot({
    this.playing = false,
    this.completed = false,
    this.buffering = false,
    this.duration = Duration.zero,
    this.volume = 100,
    this.rate = 1,
    this.audioTracks = const [],
  });

  final bool playing;

  /// The file reached its end.
  final bool completed;

  final bool buffering;

  /// Zero until the engine has read the file's length.
  final Duration duration;

  /// Nought to a hundred, as the engine holds it.
  final double volume;

  final double rate;

  /// The open file's audio tracks, in the engine's order.
  final List<PlayerTrack> audioTracks;

  /// Whether the file is long enough to place a position on.
  bool get hasDuration => duration > Duration.zero;

  @override
  List<Object?> get props => [
    playing,
    completed,
    buffering,
    duration,
    volume,
    rate,
    audioTracks,
  ];
}
