import 'package:learnflex/features/player/domain/entities/loop_range.dart';
import 'package:learnflex/features/player/domain/entities/playback_snapshot.dart';
import 'package:learnflex/features/player/domain/entities/player_track.dart';

/// The playback engine, as the app uses it (SPEC › Video playback): what it is
/// doing, and the handful of things the player asks of it.
///
/// media_kit sits behind this port so nothing above it — the session bloc, the
/// controls cubit, the control bar — names the engine, and a test can run the
/// session against a double. The one thing that does not cross it is the
/// engine's own video surface: the adapter hands that to the widget that draws
/// frames, which is the only place it is of any use.
abstract interface class VideoPlayerRepository {
  /// Playback time, many times a second. The timeline, the subtitle overlay and
  /// the session's line watch subscribe to this; the session state does not
  /// carry it.
  Stream<Duration> get position;

  /// What playback is doing, whenever one of those things changes.
  Stream<PlaybackSnapshot> get state;

  /// The engine's own errors for the open file, as text.
  Stream<String> get errors;

  /// Where playback is now, without waiting for the next tick.
  Duration get positionNow;

  /// What playback is doing now.
  PlaybackSnapshot get now;

  /// Opens [path] and holds it there until [play], so the pre-watch screen is
  /// not playing underneath.
  Future<void> open(String path, {bool play = false});

  Future<void> play();

  Future<void> pause();

  Future<void> playOrPause();

  Future<void> seek(Duration to);

  Future<void> setVolume(double volume);

  Future<void> setRate(double rate);

  Future<void> selectAudioTrack(PlayerTrack track);

  /// The track the engine is playing. It reports `auto` until one is chosen by
  /// hand, so the menu asks this rather than reading the reported id.
  Future<String?> playingAudioTrackId();

  Future<void> setLoop(LoopRange loop);

  /// The engine's frame step, which also pauses.
  Future<void> stepFrame();

  /// Turns the window's own fullscreen on or off, rather than a route's.
  Future<void> setFullscreen(bool fullscreen);

  Future<void> dispose();
}
