import 'dart:async';

import 'package:learnflex/features/player/domain/entities/playback_snapshot.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';

/// R and S (SPEC › Keyboard shortcuts): back to the start of the line being
/// heard, or of the last one, optionally at three-quarter speed for the length
/// of that one line.
///
/// The slow replay listens to the position until the line ends and then puts
/// the rate back, so it holds the one subscription it made. The session cancels
/// it when the line is replayed again, when another file opens and when the
/// screen goes away.
class ReplayLine {
  ReplayLine(this._player);

  /// What S replays at, which is not one of the speed menu's own steps.
  static const slowRate = 0.75;

  final VideoPlayerRepository _player;

  StreamSubscription<Duration>? _slow;

  /// Replays the line heard at [position], which is playback time; the cues run
  /// [offset] ahead of it. Answers false when no line has been heard yet.
  bool call({
    required List<Cue> cues,
    required Duration position,
    required Duration offset,
    bool slow = false,
  }) {
    final at = lastStarted(cues, position - offset);
    if (at < 0) return false;
    final cue = cues[at];
    stopSlowReplay();
    if (slow) {
      // S pressed while already slow: the rate to come back to is normal, not
      // the one being left.
      final before = _player.now.rate == slowRate
          ? PlaybackSnapshot.normalRate
          : _player.now.rate;
      unawaited(_player.setRate(slowRate));
      _slow = _player.position.listen((p) {
        if (p < cue.end + offset) return;
        unawaited(_player.setRate(before));
        stopSlowReplay();
      });
    }
    unawaited(_player.seek(cue.start + offset));
    unawaited(_player.play());
    return true;
  }

  /// Drops a slow replay that has not finished, leaving the rate where it is.
  void stopSlowReplay() {
    unawaited(_slow?.cancel());
    _slow = null;
  }
}
