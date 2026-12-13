import 'dart:async';

import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/motion_manager.dart';
import 'package:learnflex/features/library/presentation/widgets/hover_preview_frame.dart';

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
}

/// The hero's muted preview of the featured video: the passage a little
/// before where the learner stopped, looping quietly behind the title and
/// the resume button. The backdrop around it takes the tap that plays the
/// video from the saved position.
class HeroVideoPreview extends StatefulWidget {
  const HeroVideoPreview({
    super.key,
    required this.path,
    required this.position,
    this.duration,
    required this.playing,
    required this.createPlayback,
    this.controller,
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

  /// The shared preview engine above hero and hovers; when set, this
  /// preview registers its source there instead of owning an engine,
  /// yields the engine to a hover snippet, and resumes on switch-back.
  /// Null keeps the legacy own-engine behavior.
  final HoverPreviewController? controller;

  @override
  State<HeroVideoPreview> createState() => _HeroVideoPreviewState();
}

class _HeroVideoPreviewState extends State<HeroVideoPreview> {
  HeroPreviewPlayback? _playback;
  final _subs = <StreamSubscription<Object?>>[];

  /// This preview's source token on the shared engine; null in legacy
  /// own-engine mode.
  Object? _heroToken;

  /// Whether the shared engine currently shows this preview's source.
  /// Always true in legacy mode, where no other source can take over.
  bool get _isCurrentHero {
    final controller = widget.controller;
    final token = _heroToken;
    return controller == null || (token != null && controller.isCurrent(token));
  }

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
    final controller = widget.controller;
    if (controller != null) {
      await _openShared(controller);
      return;
    }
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

  /// Shared-engine open: register this source with the controller and
  /// open it only if the engine is free (or already ours) — a hover
  /// snippet in flight keeps the engine until it switches back.
  Future<void> _openShared(HoverPreviewController controller) async {
    final HeroPreviewPlayback playback;
    try {
      final acquired = controller.acquireEngine();
      if (acquired == null) throw StateError('preview engine disposed');
      playback = acquired;
    } catch (error) {
      _onError(error);
      return;
    }
    final token = Object();
    _heroToken = token;
    controller.registerHero(
      token,
      widget.path,
      _startAt,
      _endAt,
      widget.playing,
    );
    controller.framesReadyForLoaded.addListener(_onFramesStateChanged);
    controller.currentToken.addListener(_onCurrentChanged);
    _playback = playback;
    _subs
      ..add(playback.position.listen(_onPosition, onError: _onError))
      ..add(
        playback.duration.listen((d) {
          if (_isCurrentHero) _knownDuration = d;
        }, onError: _onError),
      )
      ..add(playback.completed.listen(_onCompleted, onError: _onError));
    _subs.add(playback.errors.listen(_onError));
    if (controller.isIdle || controller.isCurrent(token)) {
      try {
        await controller.openFor(
          token,
          widget.path,
          startAt: _startAt,
          endAt: _endAt,
          playing: widget.playing,
        );
      } catch (error) {
        if (_isCurrentHero) _onError(error);
      }
    }
  }

  void _onPosition(Duration at) {
    if (!mounted || _failed || !_isCurrentHero) return;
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
    if (!done || !mounted || _failed || !widget.playing || !_isCurrentHero) {
      return;
    }
    _backToStart();
  }

  Future<void> _backToStart() async {
    if (!_isCurrentHero) return;
    try {
      await _playback?.seek(_startAt);
      if (!_isCurrentHero) return;
      if (widget.playing) await _playback?.setPlaying(true);
    } catch (error) {
      _onError(error);
    }
  }

  void _onError(Object _) {
    if (!mounted || _failed || !_isCurrentHero) return;
    setState(() => _failed = true);
  }

  /// Frame readiness is controller state for the loaded path: it carries
  /// over seek-only switches (no new params event fires), so regaining
  /// ownership after a same-file hover is visible immediately, while a
  /// new-path open clears it until frames arrive again.
  void _onFramesStateChanged() {
    final controller = widget.controller;
    if (!mounted || _failed || controller == null || !_isCurrentHero) return;
    final ready = controller.framesReadyForLoaded.value;
    if (ready != _ready) setState(() => _ready = ready);
  }

  void _onCurrentChanged() {
    // Ownership returned via a seek-only switch carries readiness over;
    // sync from the controller state rather than resetting.
    _onFramesStateChanged();
  }

  @override
  void didUpdateWidget(HeroVideoPreview old) {
    super.didUpdateWidget(old);
    if (old.playing == widget.playing) return;
    final controller = widget.controller;
    if (controller != null) {
      // Record the desired state; it applies now only if this preview
      // still owns the shared engine, else on switch-back.
      final token = _heroToken;
      if (token != null) controller.setHeroPlaying(widget.playing);
      return;
    }
    if (_failed) return;
    _playback?.setPlaying(widget.playing).catchError((Object error) {
      _onError(error);
    });
  }

  @override
  void dispose() {
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    final controller = widget.controller;
    if (controller != null) {
      controller.currentToken.removeListener(_onCurrentChanged);
      controller.framesReadyForLoaded.removeListener(_onFramesStateChanged);
      // Shared engine: unregister (pausing it if it was ours) but never
      // dispose it — the screen-level controller owns that, once.
      final token = _heroToken;
      if (token != null) controller.clearHero(token);
    } else {
      final playback = _playback;
      if (playback != null) unawaited(playback.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playback = _playback;
    if (_failed || playback == null) return const SizedBox.shrink();
    final controller = widget.controller;
    if (controller == null) return _buildStack(mine: true);
    // Shared engine: show the video only while this source owns it — a
    // hover snippet on the same engine must not appear in the hero.
    return ValueListenableBuilder<Object?>(
      valueListenable: controller.currentToken,
      builder: (context, current, _) =>
          _buildStack(mine: identical(current, _heroToken)),
    );
  }

  Widget _buildStack({required bool mine}) {
    final playback = _playback!;
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedOpacity(
          opacity: _ready && mine ? 1 : 0,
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
