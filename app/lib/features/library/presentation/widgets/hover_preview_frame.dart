import 'dart:async';

import 'package:flutter/material.dart';
import 'package:learnflex/core/design/motion_manager.dart';
import 'package:learnflex/features/library/presentation/widgets/hero_video_preview.dart';

/// How long the pointer rests on a frame before its snippet starts: long
/// enough that sweeping across the grid creates no players, short enough to
/// feel like the pointer asked. Tune it here.
const _hoverDebounce = Duration(milliseconds: 350);

/// How far before the saved position a hover snippet starts, mirroring the
/// hero preview: far enough back to be inside the moment again.
const _snippetRewind = Duration(seconds: 10);

/// How long a hover snippet plays before looping back to its start,
/// mirroring the hero preview's pass.
const _snippetWindow = Duration(seconds: 30);

/// A card frame that plays a muted snippet of its video while the pointer
/// rests on it, over the still it wraps. One engine is built per hover —
/// the same [HeroPreviewPlayback] factory the hero preview uses — held
/// only while the pointer stays, and released on exit or unmount, so a
/// sweep across the grid creates nothing and leaks nothing.
class HoverPreviewFrame extends StatefulWidget {
  const HoverPreviewFrame({
    super.key,
    required this.child,
    required this.path,
    this.position = Duration.zero,
    this.duration,
    this.createPlayback,
  });

  /// The still frame, shown whenever no snippet is playing.
  final Widget child;

  /// The video's file.
  final String path;

  /// Where the learner stopped; the snippet starts [_snippetRewind] before
  /// it, as the hero preview does.
  final Duration position;

  /// The file's length when known, bounding the snippet's pass.
  final Duration? duration;

  /// Builds the muted engine for a snippet; null disables hover playback
  /// and the still simply stays.
  final HeroPreviewPlayback Function()? createPlayback;

  @override
  State<HoverPreviewFrame> createState() => _HoverPreviewFrameState();
}

class _HoverPreviewFrameState extends State<HoverPreviewFrame> {
  HeroPreviewPlayback? _playback;
  final _subs = <StreamSubscription<Object?>>[];
  Timer? _timer;

  /// Bumped on every enter, exit, path change and dispose: an open started
  /// under an older generation releases its engine instead of showing it.
  int _generation = 0;

  /// Whether the pointer is currently over the frame, so a path change
  /// under a stationary pointer restarts the cycle for the new file.
  bool _hovering = false;

  /// Whether the current engine's `open()` is still in flight. An engine
  /// released while opening is not disposed by the release — only its
  /// subscriptions are cancelled — and its completion branch (below)
  /// disposes it exactly once. Disposing twice throws in the real engine,
  /// so this flag is what makes disposal exactly-once per instance.
  bool _openPending = false;

  /// The snippet's picture has begun to arrive, so it may fade in.
  bool _ready = false;

  /// The engine gave up: the still stays and nothing shows here.
  bool _failed = false;

  /// A loop back to the start is in flight, until the position falls
  /// behind the end again.
  bool _looping = false;

  /// Where the snippet starts: [_snippetRewind] before the saved
  /// position, never before the file's own start.
  Duration get _startAt => widget.position <= _snippetRewind
      ? Duration.zero
      : widget.position - _snippetRewind;

  /// Where the snippet ends: [_snippetWindow] on, or the file's end when
  /// that comes first; null while the length is unknown.
  Duration? get _endAt {
    final known = widget.duration;
    if (known == null) return null;
    final end = _startAt + _snippetWindow;
    return end < known ? end : known;
  }

  void _enter() {
    _hovering = true;
    if (widget.createPlayback == null) return;
    _beginDebounce();
  }

  /// Starts a debounce towards opening, under a fresh generation.
  void _beginDebounce() {
    final generation = ++_generation;
    _timer?.cancel();
    _timer = Timer(_hoverDebounce, () {
      if (mounted && generation == _generation) _start(generation);
    });
  }

  void _exit() {
    _hovering = false;
    _generation++;
    _timer?.cancel();
    _timer = null;
    _releasePlayback();
    if (mounted) {
      setState(() {
        _ready = false;
        _failed = false;
        _looping = false;
      });
    }
  }

  Future<void> _start(int generation) async {
    final createPlayback = widget.createPlayback;
    if (createPlayback == null) return;
    final HeroPreviewPlayback playback;
    try {
      playback = createPlayback();
    } catch (_) {
      return;
    }
    if (!mounted || generation != _generation) {
      unawaited(playback.dispose());
      return;
    }
    _playback = playback;
    // Every callback captures its own engine: an event from a superseded
    // engine must never act on the successor that replaced it.
    _subs
      ..add(
        playback.position.listen(
          (at) => _onPosition(playback, at),
          onError: (Object e) => _onError(playback, e),
        ),
      )
      ..add(
        playback.completed.listen(
          (done) => _onCompleted(playback, done),
          onError: (Object e) => _onError(playback, e),
        ),
      )
      ..add(playback.errors.listen((Object e) => _onError(playback, e)));
    _openPending = true;
    setState(() {
      _ready = false;
      _failed = false;
      _looping = false;
    });
    try {
      await playback.open(
        widget.path,
        startAt: _startAt,
        endAt: _endAt,
        playing: true,
      );
    } catch (error) {
      // The open is over either way, so a still-current engine may now be
      // disposed through the shared release. A stale engine was already
      // released (without disposing, per [_openPending]) by the exit,
      // path change or error that superseded it: dispose it here, once.
      if (identical(_playback, playback)) {
        _openPending = false;
        if (mounted && generation == _generation) {
          _onError(playback, error);
        } else {
          _releasePlayback();
        }
      } else {
        unawaited(playback.dispose());
      }
      return;
    }
    // The pointer left (or the file changed) while this engine was
    // opening: release it rather than show a snippet nobody is hovering
    // over. Only the engine still current may go through the shared
    // release — a successor that already took its place keeps its
    // subscriptions and its life; this stale one is disposed locally.
    // A release that happened mid-open disposed nothing (see
    // [_openPending]), so this disposal is the engine's only one.
    if (identical(_playback, playback)) {
      _openPending = false;
      if (!mounted || generation != _generation) {
        _releasePlayback();
        return;
      }
      setState(() {});
    } else {
      unawaited(playback.dispose());
    }
  }

  void _onPosition(HeroPreviewPlayback source, Duration at) {
    if (!mounted || _failed || !identical(_playback, source)) return;
    if (!_ready) setState(() => _ready = true);
    final end = _endAt;
    if (end == null || at < end) {
      _looping = false;
      return;
    }
    if (_looping) return;
    _looping = true;
    _backToStart(source);
  }

  void _onCompleted(HeroPreviewPlayback source, bool done) {
    if (!done || !mounted || _failed || !identical(_playback, source)) {
      return;
    }
    _backToStart(source);
  }

  Future<void> _backToStart(HeroPreviewPlayback source) async {
    try {
      await source.seek(_startAt);
      await source.setPlaying(true);
    } catch (error) {
      _onError(source, error);
    }
  }

  void _onError(HeroPreviewPlayback source, Object _) {
    // A late error from a superseded engine (e.g. its seek failing after
    // a successor started) must not release the successor or fail the
    // current snippet; the stale engine is disposed by its own
    // completion/release paths, exactly once.
    if (!mounted || _failed || !identical(_playback, source)) return;
    _releasePlayback();
    setState(() {
      _failed = true;
      _ready = false;
    });
  }

  void _releasePlayback() {
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    _subs.clear();
    final playback = _playback;
    _playback = null;
    final pending = _openPending;
    _openPending = false;
    // An engine whose open is still in flight is disposed by its
    // completion branch instead — disposing it here too would be a
    // second dispose when that branch runs.
    if (playback != null && !pending) unawaited(playback.dispose());
  }

  @override
  void didUpdateWidget(HoverPreviewFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path == widget.path) return;
    // The slot now shows another file (a keyless list shifted under the
    // pointer): the old engine and any pending open belong to the old
    // file. Release them, and if the pointer never left, restart the
    // cycle for the new path, debounce included.
    _generation++;
    _timer?.cancel();
    _timer = null;
    _releasePlayback();
    _ready = false;
    _failed = false;
    _looping = false;
    if (_hovering && widget.createPlayback != null) _beginDebounce();
  }

  @override
  void dispose() {
    _generation++;
    _timer?.cancel();
    _releasePlayback();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playback = _playback;
    return MouseRegion(
      onEnter: (_) => _enter(),
      onExit: (_) => _exit(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (playback != null && !_failed)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _ready ? 1 : 0,
                  duration: AppMotion.quick,
                  child: playback.video(context),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
