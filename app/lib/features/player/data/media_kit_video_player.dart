import 'dart:async';

import 'package:learnflex/features/player/data/player_window.dart';
import 'package:learnflex/features/player/domain/entities/loop_range.dart';
import 'package:learnflex/features/player/domain/entities/playback_snapshot.dart';
import 'package:learnflex/features/player/domain/entities/player_track.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// [VideoPlayerRepository] over media_kit and libmpv (SPEC › Video playback):
/// the original file, decoded as it is, with no transcoding anywhere.
///
/// The engine reports what it is doing as a dozen separate streams. They are
/// folded into one [PlaybackSnapshot] here, so everything above this file hears
/// about a change once instead of watching the engine's own fields.
///
/// One instance serves the whole run. mpv is built to be handed file after
/// file, and the `Video` widget does not tear down the controller it was given,
/// so a learner opening a second film reuses the engine rather than building
/// another.
class MediaKitVideoPlayer implements VideoPlayerRepository {
  MediaKitVideoPlayer({this.window = const PlayerWindow()}) {
    // The app turns rotated video itself, by the angle `POST /media/open`
    // returns: libmpv 0.34's CPU output path asserts on rotated frames and takes
    // the process with it (docs/DECISIONS.md).
    _mpv.setProperty('video-rotate', 'no');
    for (final changed in <Stream<Object?>>[
      _player.stream.playing,
      _player.stream.completed,
      _player.stream.buffering,
      _player.stream.duration,
      _player.stream.volume,
      _player.stream.rate,
      _player.stream.tracks,
    ]) {
      _watching.add(changed.listen((_) => _publish()));
    }
  }

  final Player _player = Player();

  /// The app window whose fullscreen the player drives.
  final PlayerWindow window;
  final _snapshots = StreamController<PlaybackSnapshot>.broadcast();
  final _watching = <StreamSubscription<Object?>>[];

  late final VideoController _controller = VideoController(_player);

  NativePlayer get _mpv => _player.platform as NativePlayer;

  /// The engine's video surface, for the one widget that draws frames.
  VideoController get surface => _controller;

  @override
  Stream<Duration> get position => _player.stream.position;

  @override
  Stream<PlaybackSnapshot> get state => _snapshots.stream;

  @override
  Stream<String> get errors => _player.stream.error;

  @override
  Duration get positionNow => _player.state.position;

  @override
  PlaybackSnapshot get now => _snapshot();

  @override
  Future<void> open(String path, {bool play = false}) =>
      _player.open(Media(path), play: play);

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> playOrPause() => _player.playOrPause();

  @override
  Future<void> seek(Duration to) => _player.seek(to);

  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);

  @override
  Future<void> setRate(double rate) => _player.setRate(rate);

  @override
  Future<void> selectAudioTrack(PlayerTrack track) =>
      _player.setAudioTrack(AudioTrack(track.id, track.title, track.language));

  @override
  Future<String?> playingAudioTrackId() async {
    // Empty is how the engine answers for a property it cannot report, which is
    // the same as not knowing which track is playing.
    final id = await _mpv.getProperty('aid');
    return id.isEmpty ? null : id;
  }

  @override
  Future<void> setLoop(LoopRange loop) async {
    // 'no' is what clears an end. mpv keeps its own loop across files, so an
    // end that is left set is heard again in the next one.
    await _mpv.setProperty('ab-loop-a', _loopEnd(loop.a));
    await _mpv.setProperty('ab-loop-b', _loopEnd(loop.b));
  }

  @override
  Future<void> stepFrame() => _mpv.command(['frame-step']);

  @override
  Future<void> setFullscreen(bool fullscreen) =>
      window.setFullscreen(fullscreen);

  PlaybackSnapshot _snapshot() {
    final state = _player.state;
    return PlaybackSnapshot(
      playing: state.playing,
      completed: state.completed,
      buffering: state.buffering,
      duration: state.duration,
      volume: state.volume,
      rate: state.rate,
      audioTracks: [
        for (final track in state.tracks.audio)
          // mpv lists 'auto' and 'no' among the tracks; neither is a stream.
          if (track.id != 'auto' && track.id != 'no')
            PlayerTrack(
              id: track.id,
              title: track.title,
              language: track.language,
              codec: track.codec,
              channels: track.channelscount,
              isDefault: track.isDefault ?? false,
            ),
      ],
    );
  }

  void _publish() {
    if (!_snapshots.isClosed) _snapshots.add(_snapshot());
  }

  /// mpv takes an end as seconds, and 'no' for an end that is not set.
  static String _loopEnd(Duration? at) => at == null
      ? 'no'
      : '${at.inMicroseconds / Duration.microsecondsPerSecond}';
}
