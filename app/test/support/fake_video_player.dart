import 'dart:async';

import 'package:learnflex/features/player/domain/entities/loop_range.dart';
import 'package:learnflex/features/player/domain/entities/playback_snapshot.dart';
import 'package:learnflex/features/player/domain/entities/player_track.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';

/// A playback engine a test drives by hand: it records what it was asked to do,
/// and reports what the test tells it to.
///
/// media_kit's own streams are broadcast and land a microtask later, which is
/// what [report] imitates — a test that needs the engine's news to have arrived
/// awaits `pumpEventQueue()`.
class FakeVideoPlayer implements VideoPlayerRepository {
  final _positions = StreamController<Duration>.broadcast();
  final _states = StreamController<PlaybackSnapshot>.broadcast();
  final _engineErrors = StreamController<String>.broadcast();

  PlaybackSnapshot snapshot = const PlaybackSnapshot();
  Duration at = Duration.zero;

  final opened = <String>[];
  final seeks = <Duration>[];
  final rates = <double>[];
  final volumes = <double>[];
  final loops = <LoopRange>[];
  final fullscreen = <bool>[];
  final tracks = <PlayerTrack>[];
  var plays = 0;
  var pauses = 0;
  var frames = 0;
  String? audioTrack;

  @override
  Stream<Duration> get position => _positions.stream;

  @override
  Stream<PlaybackSnapshot> get state => _states.stream;

  @override
  Stream<String> get errors => _engineErrors.stream;

  @override
  Duration get positionNow => at;

  @override
  PlaybackSnapshot get now => snapshot;

  @override
  Future<void> open(String path, {bool play = false}) async => opened.add(path);

  @override
  Future<void> play() async => plays++;

  @override
  Future<void> pause() async => pauses++;

  @override
  Future<void> playOrPause() async => snapshot.playing ? pauses++ : plays++;

  @override
  Future<void> seek(Duration to) async {
    at = to;
    seeks.add(to);
  }

  @override
  Future<void> setVolume(double volume) async => volumes.add(volume);

  @override
  Future<void> setRate(double rate) async {
    rates.add(rate);
    report(rate: rate);
  }

  @override
  Future<void> selectAudioTrack(PlayerTrack track) async {
    tracks.add(track);
    audioTrack = track.id;
  }

  @override
  Future<String?> playingAudioTrackId() async => audioTrack;

  @override
  Future<void> setLoop(LoopRange loop) async => loops.add(loop);

  @override
  Future<void> stepFrame() async => frames++;

  @override
  Future<void> setFullscreen(bool fullscreen) async =>
      this.fullscreen.add(fullscreen);

  /// Moves playback, as the engine does between ticks.
  void seekTo(Duration to) {
    at = to;
    _positions.add(to);
  }

  /// Reports a change, keeping whatever the test did not name.
  void report({
    bool? playing,
    bool? completed,
    bool? buffering,
    Duration? duration,
    double? volume,
    double? rate,
    List<PlayerTrack>? audioTracks,
  }) {
    snapshot = PlaybackSnapshot(
      playing: playing ?? snapshot.playing,
      completed: completed ?? snapshot.completed,
      buffering: buffering ?? snapshot.buffering,
      duration: duration ?? snapshot.duration,
      volume: volume ?? snapshot.volume,
      rate: rate ?? snapshot.rate,
      audioTracks: audioTracks ?? snapshot.audioTracks,
    );
    _states.add(snapshot);
  }

  /// The engine's own words about the open file.
  void fail(String message) => _engineErrors.add(message);

  Future<void> close() async {
    await _positions.close();
    await _states.close();
    await _engineErrors.close();
  }
}
