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

/// The one preview engine for the whole library surface — hero and card
/// hovers alike — owned above them (by the library screen). Built lazily
/// on first use through the preview factory, then reused across every
/// source switch: no per-hover create/dispose churn (which raced native
/// texture teardown and silenced later hovers), and no two engines ever
/// hold the same file at once (which left the resume video's snippet
/// dark beside the hero's paused copy of it). Disposed exactly once,
/// when the owner unmounts; source switches never dispose it.
class HoverPreviewController {
  HoverPreviewController(this._create);

  final HeroPreviewPlayback Function() _create;
  HeroPreviewPlayback? _engine;
  Object? _currentToken;
  bool _disposed = false;

  /// The file the engine currently has loaded, so switching to the same
  /// file again seeks inside it instead of re-opening it.
  String? _loadedPath;

  /// The hero's registered source, switched back to when a hover ends.
  Object? _heroToken;
  String? _heroPath;
  Duration _heroStartAt = Duration.zero;
  Duration? _heroEndAt;
  bool _heroDesiredPlaying = false;

  /// Whether a snippet is currently switching/playing: the hero preview
  /// pauses while this is true, so only one decoder runs at a time.
  final ValueNotifier<bool> snippetActive = ValueNotifier(false);

  /// Which source token currently owns the engine, for views that must
  /// hide when another source takes over (the hero backdrop).
  final ValueNotifier<Object?> currentToken = ValueNotifier(null);

  /// Whether frames are ready for the currently loaded path, driven by
  /// the engine's own frames signal. Seek-only switches emit no new
  /// params event (the stream is broadcast with no replay), so this
  /// carried-over state is what lets a same-file switchback or snippet
  /// become visible immediately; a new-path open resets it until the
  /// engine reports frames for that path.
  final ValueNotifier<bool> framesReadyForLoaded = ValueNotifier(false);

  StreamSubscription<bool>? _framesSub;

  void _setCurrent(Object? token) {
    _currentToken = token;
    currentToken.value = token;
  }

  /// Whether [token] is the source the engine is currently bound to.
  bool isCurrent(Object token) => identical(_currentToken, token);

  /// Whether no hover currently owns the engine.
  bool get isIdle => _currentToken == null;

  /// The shared engine, built on first use; null once disposed or when
  /// building it fails (the next hover retries the build).
  HeroPreviewPlayback? acquireEngine() {
    if (_disposed) return null;
    final existing = _engine;
    if (existing != null) return existing;
    try {
      final created = _create();
      _engine = created;
      if (created is FramesReadyPlayback) {
        _framesSub = created.framesReady.listen((ready) {
          if (!_disposed) framesReadyForLoaded.value = ready;
        }, onError: (Object _) {});
      }
      return created;
    } catch (_) {
      return null;
    }
  }

  /// Registers the hero's source, to switch back to when a hover ends.
  void registerHero(
    Object token,
    String path,
    Duration startAt,
    Duration? endAt,
    bool playing,
  ) {
    _heroToken = token;
    _heroPath = path;
    _heroStartAt = startAt;
    _heroEndAt = endAt;
    _heroDesiredPlaying = playing;
  }

  /// The hero's desired playing state, applied now if it owns the
  /// engine, else when the engine switches back to it.
  void setHeroPlaying(bool playing) {
    _heroDesiredPlaying = playing;
    final token = _heroToken;
    if (token != null && isCurrent(token) && _engine != null) {
      unawaited(_engine!.setPlaying(playing));
    }
  }

  /// Unregisters the hero; pauses the engine if it still owns it.
  void clearHero(Object token) {
    if (!identical(_heroToken, token)) return;
    _heroToken = null;
    _heroPath = null;
    if (identical(_currentToken, token)) {
      _setCurrent(null);
      snippetActive.value = false;
      final engine = _engine;
      if (engine != null) unawaited(engine.setPlaying(false));
    }
  }

  /// Opens [path] for [token] — or, when the engine already has that
  /// file loaded, seeks inside it instead of re-opening it. Hero tokens
  /// bind without marking a snippet active; hover tokens mark one.
  Future<void> openFor(
    Object token,
    String path, {
    required Duration startAt,
    Duration? endAt,
    required bool playing,
  }) async {
    final engine = _engine;
    if (engine == null || _disposed) return;
    _setCurrent(token);
    snippetActive.value = !identical(token, _heroToken);
    if (_loadedPath == path) {
      // Already presenting this file: seek inside it. Frame readiness
      // carries over — no new params event will fire for a seek.
      await engine.seek(startAt);
      if (_disposed || !isCurrent(token)) return;
      await engine.setPlaying(playing);
    } else {
      framesReadyForLoaded.value = false;
      try {
        await engine.open(
          path,
          startAt: startAt,
          endAt: endAt,
          playing: playing,
        );
      } catch (_) {
        _loadedPath = null;
        framesReadyForLoaded.value = false;
        rethrow;
      }
      // Only a successful open may claim the path as loaded: a failed
      // one must retry as an open next time, never as a seek. A stale
      // completion must not leave the engine playing unseen.
      _loadedPath = path;
      if (_disposed) return;
      if (!isCurrent(token)) pauseIfIdle();
    }
  }

  /// Ends [token]'s hover: switches back to the hero's source if one is
  /// registered, else pauses the engine if it still owns it.
  void stopFor(Object token) {
    if (!identical(_currentToken, token)) return;
    _setCurrent(null);
    final engine = _engine;
    final heroToken = _heroToken;
    final heroPath = _heroPath;
    if (engine != null && heroToken != null && heroPath != null && !_disposed) {
      unawaited(
        openFor(
          heroToken,
          heroPath,
          startAt: _heroStartAt,
          endAt: _heroEndAt,
          playing: _heroDesiredPlaying,
        ),
      );
    } else {
      snippetActive.value = false;
      if (engine != null) unawaited(engine.setPlaying(false));
    }
  }

  /// Pauses the engine if nobody owns it — for an `open` that completed
  /// after its hover already ended (its play request raced the stop).
  void pauseIfIdle() {
    if (_currentToken == null && _engine != null) {
      unawaited(_engine!.setPlaying(false));
    }
  }

  /// Releases the shared engine, once. Later calls are no-ops.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _setCurrent(null);
    snippetActive.value = false;
    framesReadyForLoaded.value = false;
    final sub = _framesSub;
    _framesSub = null;
    if (sub != null) unawaited(sub.cancel());
    _loadedPath = null;
    final engine = _engine;
    _engine = null;
    if (engine != null) unawaited(engine.dispose());
  }
}

/// A card frame that plays a muted snippet of its video while the pointer
/// rests on it, over the still it wraps. The snippet runs on the shared
/// [HoverPreviewController] above the cards — this frame only asks for
/// its file after the debounce, stops asking on exit, and never creates
/// or disposes an engine itself. The video layer fades in only when
/// frames actually arrive (or, on engines without that signal, on first
/// position), so a file mpv cannot present shows its still, never black;
/// late frames still fade in whenever they come.
class HoverPreviewFrame extends StatefulWidget {
  const HoverPreviewFrame({
    super.key,
    required this.child,
    required this.path,
    this.position = Duration.zero,
    this.duration,
    this.controller,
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

  /// The shared hover engine above the cards; null disables hover
  /// playback and the still simply stays.
  final HoverPreviewController? controller;

  @override
  State<HoverPreviewFrame> createState() => _HoverPreviewFrameState();
}

class _HoverPreviewFrameState extends State<HoverPreviewFrame> {
  HeroPreviewPlayback? _playback;
  Object? _token;
  VoidCallback? _framesListener;
  final _subs = <StreamSubscription<Object?>>[];
  Timer? _timer;

  /// Bumped on every enter, exit, path change and dispose: a debounce
  /// started under an older generation never opens.
  int _generation = 0;

  /// Whether the pointer is currently over the frame, so a path change
  /// under a stationary pointer restarts the cycle for the new file.
  bool _hovering = false;

  /// The snippet's picture has begun to arrive, so it may fade in.
  bool _ready = false;

  /// The engine gave up for this hover: the still stays until the
  /// pointer leaves and comes back.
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

  /// Whether [source]/[token] still own the shared engine's picture.
  bool _isCurrent(HeroPreviewPlayback source, Object? token) =>
      token != null &&
      identical(_playback, source) &&
      (widget.controller?.isCurrent(token) ?? false);

  void _enter() {
    _hovering = true;
    if (widget.controller == null) return;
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
    _stopAndDetach();
    if (mounted) {
      setState(() {
        _ready = false;
        _failed = false;
        _looping = false;
      });
    }
  }

  Future<void> _start(int generation) async {
    final controller = widget.controller;
    if (controller == null || !mounted) return;
    final engine = controller.acquireEngine();
    if (engine == null || !mounted || generation != _generation) return;
    final token = Object();
    _token = token;
    _playback = engine;
    // Every callback captures its own engine and token: an event from a
    // superseded hover must never act on the current one.
    _subs
      ..add(
        engine.position.listen(
          (at) => _onPosition(engine, token, at),
          onError: (Object e) => _onError(engine, token, e),
        ),
      )
      ..add(
        engine.completed.listen(
          (done) => _onCompleted(engine, token, done),
          onError: (Object e) => _onError(engine, token, e),
        ),
      )
      ..add(engine.errors.listen((Object e) => _onError(engine, token, e)));
    if (engine is FramesReadyPlayback) {
      // Engines that can report frame arrival gate the fade-in on the
      // controller's carried-over readiness state (see [_onPosition] for
      // the position-only fallback). Listening to the notifier also
      // catches readiness that arrived before this hover began.
      _framesListener = _onFramesChanged;
      controller.framesReadyForLoaded.addListener(_framesListener!);
    }
    setState(() {
      _ready = false;
      _failed = false;
      _looping = false;
    });
    try {
      await controller.openFor(
        token,
        widget.path,
        startAt: _startAt,
        endAt: _endAt,
        playing: true,
      );
    } catch (error) {
      // A failed open fails this hover only; the shared engine itself is
      // kept for the next hover to retry on. A stale completion (hover
      // ended or superseded meanwhile) must still pause an idle engine:
      // the completed open may have left it playing unseen.
      if (_isCurrent(engine, token)) {
        _onError(engine, token, error);
      } else {
        controller.pauseIfIdle();
      }
      return;
    }
    // This hover ended (or was superseded) while its open was in flight:
    // if nobody owns the engine now, make sure the completed open did
    // not leave it playing unseen. This also covers an unmounted frame
    // (its token was stopped in dispose), where setState is off limits.
    if (_isCurrent(engine, token)) {
      if (mounted) {
        setState(() {
          // Seek-only switches carry frame readiness over in the
          // controller (no new params event fires): reflect it now.
          if (engine is FramesReadyPlayback) {
            _ready = controller.framesReadyForLoaded.value;
          }
        });
      }
    } else {
      controller.pauseIfIdle();
    }
  }

  /// Frames have actually arrived (controller state): the one signal
  /// that may fade the snippet in. Position events alone never do for
  /// capable engines — they run ahead of a black picture on files mpv
  /// cannot present. Whenever frames come, however late, fade in.
  void _onFramesChanged() {
    final controller = widget.controller;
    final playback = _playback;
    final token = _token;
    if (!mounted ||
        _failed ||
        _ready ||
        playback == null ||
        token == null ||
        controller == null ||
        !controller.framesReadyForLoaded.value ||
        !_isCurrent(playback, token)) {
      return;
    }
    setState(() => _ready = true);
  }

  void _onPosition(HeroPreviewPlayback source, Object token, Duration at) {
    if (!mounted || _failed || !_isCurrent(source, token)) return;
    if (source is! FramesReadyPlayback && !_ready) {
      // No frame signal on this engine: first position is the best
      // available evidence playback is under way.
      setState(() => _ready = true);
    }
    final end = _endAt;
    if (end == null || at < end) {
      _looping = false;
      return;
    }
    if (_looping) return;
    _looping = true;
    _backToStart(source, token);
  }

  void _onCompleted(HeroPreviewPlayback source, Object token, bool done) {
    if (!done || !mounted || _failed || !_isCurrent(source, token)) {
      return;
    }
    _backToStart(source, token);
  }

  Future<void> _backToStart(HeroPreviewPlayback source, Object token) async {
    try {
      await source.seek(_startAt);
      // The hover may have ended or been superseded during the seek:
      // never play a stale engine back to life, and never touch a
      // successor's playback. Pause only if the engine is now idle.
      if (!_isCurrent(source, token)) {
        widget.controller?.pauseIfIdle();
        return;
      }
      await source.setPlaying(true);
    } catch (error) {
      _onError(source, token, error);
    }
  }

  void _onError(HeroPreviewPlayback source, Object token, Object _) {
    // A late error from a superseded hover (e.g. its seek failing after
    // a successor token started on the same engine) must not stop or
    // fail the current snippet.
    if (!mounted || _failed || !_isCurrent(source, token)) return;
    _stopAndDetach();
    setState(() {
      _failed = true;
      _ready = false;
    });
  }

  /// Detaches this frame from the shared engine and stops the engine if
  /// this frame's token still owns it. The engine itself is never
  /// disposed here — that is the owner's job, once.
  void _stopAndDetach() {
    final listener = _framesListener;
    if (listener != null) {
      widget.controller?.framesReadyForLoaded.removeListener(listener);
      _framesListener = null;
    }
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    _subs.clear();
    final token = _token;
    _token = null;
    _playback = null;
    if (token != null) widget.controller?.stopFor(token);
  }

  @override
  void didUpdateWidget(HoverPreviewFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path == widget.path) return;
    // The slot now shows another file (a keyless list shifted under the
    // pointer): stop asking for the old file, and if the pointer never
    // left, restart the cycle for the new path, debounce included.
    _generation++;
    _timer?.cancel();
    _timer = null;
    _stopAndDetach();
    _ready = false;
    _failed = false;
    _looping = false;
    if (_hovering && widget.controller != null) _beginDebounce();
  }

  @override
  void dispose() {
    _generation++;
    _timer?.cancel();
    _stopAndDetach();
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
