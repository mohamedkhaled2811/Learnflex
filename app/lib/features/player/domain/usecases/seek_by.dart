import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';

/// The arrow keys (SPEC › Keyboard shortcuts): five seconds either way, without
/// running off the start of the file. The far end is the engine's to hold.
class SeekBy {
  const SeekBy(this._player);

  final VideoPlayerRepository _player;

  Future<void> call(Duration by) {
    final to = _player.positionNow + by;
    return _player.seek(to < Duration.zero ? Duration.zero : to);
  }
}
