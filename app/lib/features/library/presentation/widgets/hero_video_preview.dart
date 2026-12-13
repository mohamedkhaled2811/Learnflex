import 'dart:async';

import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/motion_manager.dart';

/// How far before the saved position the hero preview starts: far enough back
/// to be inside the moment again, close enough that the place is recognised.
/// Tune it here.
const _previewRewind = Duration(seconds: 10);

/// How long the preview plays before looping back to its start.
const _previewWindow = Duration(seconds: 30);

/// The accent glow breathing over the picture, at this strength.
const _glowAlpha = .16;

/// How far the glow reaches, as a gradient radius.
const _glowRadius = 1.1;

/// The muted engine behind [HeroVideoPreview]: opens one file's passage,
/// plays or holds it, and draws its frames. The media_kit implementation
/// lives in `data/`; tests stand in with a fake.
abstract interface class HeroPreviewPlayback {
  /// Where playback has got to, for the loop.
  Stream<Duration> get position;

  /// The file's length, once the engine knows it.
  Stream<Duration> get duration;

  /// Whether playback reached the end of what was opened.
  Stream<bool> get completed;

  /// Why the preview gave up, if it does: the hero falls back to its glow.
  Stream<Object> get errors;

  /// Opens [path] at [startAt], stopping at [endAt] when given, playing only
  /// when [playing] says so. Always muted.
  Future<void> open(
    String path, {
    required Duration startAt,
    Duration? endAt,
    required bool playing,
  });

  /// Plays or holds the opened passage.
  Future<void> setPlaying(bool playing);

  /// Jumps to [to], for the loop back to the start.
  Future<void> seek(Duration to);

  /// The frames, filling the hero.
  Widget video(BuildContext context);

  /// Releases the engine.
  Future<void> dispose();
}

/// A [HeroPreviewPlayback] that can report when decoded frames actually
/// arrive. Callers gate their fade-in on this when the engine offers it
/// and fall back to position alone when it does not — position can run
/// ahead of a black picture on files the output path cannot present.
abstract interface class FramesReadyPlayback implements HeroPreviewPlayback {
  /// Whether decoded frames have started arriving — true once the video
  /// track has real dimensions to show.
  Stream<bool> get framesReady;

  /// Completes once the video output exists and is subscribed, so an
  /// `open` issued afterwards cannot lose its first params event (the
  /// cold-start race: open before the controller is created misses the
  /// dimensions event entirely and the texture never sizes).
  Future<void> prepare();
}

/// The hero's muted preview of the featured video: the passage a little
/// before where the learner stopped, looping quietly behind the title and
/// the resume button. The backdrop around it takes the tap that plays the
/// video from the saved position.
///
/// The hero owns its own engine for the screen's lifetime and is never
/// paused or switched away by card hover snippets (those run on their
/// own shared engine), so hero and snippet play at the same time.
class HeroVideoPreview extends StatefulWidget {
  const HeroVideoPreview({
    super.key,
    required this.path,
    required this.position,
    this.duration,
    required this.playing,
    required this.createPlayback,
  });

  /// The featured video's file.
  final String path;

  /// Where the learner stopped; the preview starts [_previewRewind] before it.
  final Duration position;

  /// The file's length when known, bounding the preview's end.
  final Duration? duration;

  /// Whether the preview may play: the hero is on screen, uncovered.
  final bool playing;

  /// Builds the muted engine for this preview.
  final HeroPreviewPlayback Function() createPlayback;

  @override
  State<HeroVideoPreview> createState() => _HeroVideoPreviewState();
}

class _HeroVideoPreviewState extends State<HeroVideoPreview> {
  HeroPreviewPlayback? _playback;
  final _subs = <StreamSubscription<Object?>>[];

  /// The file's length as the engine reports it, when the library did not.
  Duration? _knownDuration;

  /// The picture has begun to arrive, so it may fade in over the glow.
  bool _ready = false;

  /// The engine gave up: the hero keeps its glow and nothing shows here.
  bool _failed = false;

  /// A loop back to the start is in flight, until the position falls behind
  /// the end again.
  bool _looping = false;

  /// Where the passage starts: [_previewRewind] before the saved position,
  /// never before the file's own start.
  Duration get _startAt => widget.position <= _previewRewind
      ? Duration.zero
      : widget.position - _previewRewind;

  /// Where the passage ends: [_previewWindow] on, or the file's end when
  /// that comes first; null while the length is unknown.
  Duration? get _endAt {
    final known = widget.duration ?? _knownDuration;
    if (known == null) return null;
    final end = _startAt + _previewWindow;
    return end < known ? end : known;
  }

  @override
  void initState() {
    super.initState();
    _knownDuration = widget.duration;
    _open();
  }

  Future<void> _open() async {
    final HeroPreviewPlayback playback;
    try {
      playback = widget.createPlayback();
    } catch (error) {
      _onError(error);
      return;
    }
    _playback = playback;
    _subs
      ..add(playback.position.listen(_onPosition, onError: _onError))
      ..add(
        playback.duration.listen((d) => _knownDuration = d, onError: _onError),
      )
      ..add(playback.completed.listen(_onCompleted, onError: _onError));
    if (playback is FramesReadyPlayback) {
      // Fade in only once frames actually arrive: position alone can run
      // ahead of a black picture. Engines without the signal keep the
      // position fade-in in [_onPosition].
      _subs.add(
        playback.framesReady.listen((ready) {
          if (ready &&
              mounted &&
              !_failed &&
              !_ready &&
              identical(_playback, playback)) {
            setState(() => _ready = true);
          }
        }, onError: _onError),
      );
    }
    _subs.add(playback.errors.listen(_onError));
    if (playback is FramesReadyPlayback) {
      try {
        await playback.prepare();
      } catch (error) {
        _onError(error);
        return;
      }
    }
    try {
      await playback.open(
        widget.path,
        startAt: _startAt,
        endAt: _endAt,
        playing: widget.playing,
      );
    } catch (error) {
      _onError(error);
    }
  }

  void _onPosition(Duration at) {
    if (!mounted || _failed) return;
    if (!_ready && _playback is! FramesReadyPlayback) {
      setState(() => _ready = true);
    }
    final end = _endAt;
    if (end == null || at < end) {
      _looping = false;
      return;
    }
    if (_looping) return;
    _looping = true;
    _backToStart();
  }

  void _onCompleted(bool done) {
    if (!done || !mounted || _failed || !widget.playing) return;
    _backToStart();
  }

  Future<void> _backToStart() async {
    try {
      await _playback?.seek(_startAt);
      if (widget.playing) await _playback?.setPlaying(true);
    } catch (error) {
      _onError(error);
    }
  }

  void _onError(Object _) {
    if (mounted && !_failed) setState(() => _failed = true);
  }

  @override
  void didUpdateWidget(HeroVideoPreview old) {
    super.didUpdateWidget(old);
    if (old.playing == widget.playing || _failed) return;
    _playback?.setPlaying(widget.playing).catchError((Object error) {
      _onError(error);
    });
  }

  @override
  void dispose() {
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    final playback = _playback;
    if (playback != null) unawaited(playback.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playback = _playback;
    if (_failed || playback == null) return const SizedBox.shrink();
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedOpacity(
          opacity: _ready ? 1 : 0,
          duration: AppMotion.quick,
          child: playback.video(context),
        ),
        // The accent, breathing over the picture at the top left.
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-.8, -.9),
                radius: _glowRadius,
                colors: [
                  ColorManager.accent.withValues(alpha: _glowAlpha),
                  ColorManager.transparent,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
