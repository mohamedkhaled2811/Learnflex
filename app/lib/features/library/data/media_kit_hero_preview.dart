import 'package:flutter/widgets.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/features/library/presentation/widgets/hero_video_preview.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// [HeroPreviewPlayback] over media_kit: one muted player for the hero's
/// passage, released with the preview. The full player keeps its own engine;
/// this one never makes a sound and never shows controls.
class MediaKitHeroPreviewPlayback implements FramesReadyPlayback {
  MediaKitHeroPreviewPlayback() {
    // Start video-output creation now, at construction: the controller
    // subscribes to video-params during its async creation, and an open
    // issued before that subscription lands can lose the first params
    // event (broadcast, no replay) — the texture then never sizes.
    _controller;
    // The full player turns rotated video itself, by the angle the sidecar
    // reports: libmpv 0.34's CPU output path asserts on rotated frames and
    // takes the process with it (docs/DECISIONS.md). The preview has no
    // angle to turn by, so it asks for none.
    (_player.platform as NativePlayer).setProperty('video-rotate', 'no');
  }

  final Player _player = Player();

  late final VideoController _controller = VideoController(_player);

  @override
  Stream<Duration> get position => _player.stream.position;

  @override
  Stream<Duration> get duration => _player.stream.duration;

  @override
  Stream<bool> get completed => _player.stream.completed;

  @override
  Stream<bool> get framesReady => _player.stream.videoParams
      .map((params) => (params.dw ?? 0) > 0 && (params.dh ?? 0) > 0)
      .distinct();

  @override
  Future<void> prepare() async {
    await _controller.platform.future;
  }

  @override
  Stream<Object> get errors => _player.stream.error;

  @override
  Future<void> open(
    String path, {
    required Duration startAt,
    Duration? endAt,
    required bool playing,
  }) async {
    // Unload the previous file before loading the new one, so its last
    // frame cannot present under the new file until the new file's first
    // frame lands. The stop also zeroes the video params, so
    // [framesReady] falls before [open]'s params can rise.
    await _player.stop();
    await _player.setVolume(0);
    await _player.open(
      Media(path, start: startAt, end: endAt),
      play: playing,
    );
  }

  @override
  Future<void> setPlaying(bool playing) =>
      playing ? _player.play() : _player.pause();

  // Seeking stays inside the loaded file: the texture keeps showing the
  // current frame until the seek presents its own.
  @override
  Future<void> seek(Duration to) => _player.seek(to);

  @override
  Widget video(BuildContext context) => Video(
    controller: _controller,
    fit: BoxFit.cover,
    fill: ColorManager.libraryBase,
    controls: NoVideoControls,
    wakelock: false,
    subtitleViewConfiguration: const SubtitleViewConfiguration(visible: false),
  );

  @override
  Future<void> dispose() => _player.dispose();
}
