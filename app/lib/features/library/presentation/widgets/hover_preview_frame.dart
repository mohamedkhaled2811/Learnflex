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

/// The one hover-snippet engine for the whole library surface, owned
/// above the cards (by the library screen) and separate from the hero's
/// own engine, which plays uninterrupted throughout. Built lazily on
/// the first settled hover through the preview factory, then reused
/// across every hover: no per-hover create/dispose churn (which raced
/// native texture teardown and silenced later hovers). Disposed exactly
/// once, when the owner unmounts; source switches never dispose it.
class HoverPreviewController {
  HoverPreviewController(this._create);

  final HeroPreviewPlayback Function() _create;
  HeroPreviewPlayback? _engine;
  Object? _currentToken;
  bool _disposed = false;

  /// The file the engine currently has loaded, so switching to the same
  /// file again seeks inside it instead of re-opening it.
  String? _loadedPath;

  /// Whether the current switch is ready, for listeners at the
  /// frame. Set only when both halves landed for the same generation:
  /// the engine's frames signal, and playback advancing past that
  /// switch's target (see [notePosition]). Reset at the start of
  /// every switch, so a generation can never inherit another switch's
  /// readiness — the reset is what keeps the previous file's frames
  /// off the next card.
  final ValueNotifier<bool> framesReadyForLoaded = ValueNotifier(false);

  StreamSubscription<bool>? _framesSub;

  /// Switches taken so far; every open or seek takes the next number.
  int _generation = 0;

  /// The generation the engine's frames signal last landed for.
  int _readyGeneration = 0;

  /// The path of the live generation, and the path whose frames
  /// signal last landed: a same-path seek carries the frames half
  /// over (the file demonstrably presents), while a new path clears
  /// it until its own signal lands.
  String? _generationPath;
  String? _framesReadyPath;

  /// The generation a presented position last landed for.
  int _positionedGeneration = 0;

  /// The generation whose open or seek has completed.
  int _openGeneration = 0;

  /// The start target of the live generation's switch.
  Duration _generationStartAt = Duration.zero;

  /// The first position at or beyond the live target noted since its
  /// open or seek completed; a lower qualifying position reseats it
  /// (a backward seek announces the old place before the new one).
  Duration? _positionedAnchor;

  /// Tokens whose hover ended while their switch was still pending,
  /// held until that switch runs or finishes: a retired token's switch
  /// never opens the engine. Only pending tokens retire (see
  /// [stopFor]), so this set stays bounded by in-flight switches.
  final _retiredTokens = <Object>{};

  /// Tokens with a switch queued or running, from [openFor] until the
  /// switch settles.
  final _pendingTokens = <Object>{};

  /// How many tokens currently sit retired, for tests: after settled
  /// hover-exit cycles this stays at zero.
  @visibleForTesting
  int get retiredTokenCount => _retiredTokens.length;

  /// Serializes switches: a successor's open or seek is issued only
  /// after the previous switch settles, so no completion can land
  /// after its successor's.
  Future<void> _queue = Future<void>.value();

  void _setCurrent(Object? token) {
    _currentToken = token;
  }

  /// Whether [token] is the source the engine is currently bound to.
  bool isCurrent(Object token) => identical(_currentToken, token);

  /// Whether no hover currently owns the engine.
  bool get isIdle => _currentToken == null;

  /// Whether [token]'s own switch has presented: frames arrived for
  /// its generation and a position presented after its open or seek
  /// completed.
  bool isReadyFor(Object token) =>
      _generation != 0 &&
      identical(_currentToken, token) &&
      _framesLanded &&
      _positionedGeneration == _generation;

  /// Whether the frames half of the live generation's presentation
  /// has landed, by its own signal or carried over a same-path seek.
  bool get _framesLanded =>
      _readyGeneration == _generation ||
      (_generationPath != null && _framesReadyPath == _generationPath);

  /// Records a playback position for [token]'s switch. The position
  /// half of readiness lands only when playback advances past an
  /// earlier position at or beyond the switch target: the engine
  /// announces a load (zero) and a seek or open target before its
  /// first frame presents into the shared texture, which still holds
  /// the previous file's last frame, so either announcement alone —
  /// and a stale pre-seek position beyond a backward target — must
  /// not count. Positions arriving before the switch's open or seek
  /// has completed do not count either.
  void notePosition(Object token, Duration at) {
    if (_disposed || _generation == 0 || !identical(_currentToken, token)) {
      return;
    }
    if (_openGeneration != _generation) return;
    if (_positionedGeneration == _generation) return;
    if (at < _generationStartAt) return;
    final anchor = _positionedAnchor;
    if (anchor == null || at < anchor) {
      _positionedAnchor = at;
      return;
    }
    if (at > anchor) {
      _positionedGeneration = _generation;
      _syncReady();
    }
  }

  void _syncReady() {
    framesReadyForLoaded.value =
        _generation != 0 &&
        _framesLanded &&
        _positionedGeneration == _generation;
  }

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
          if (_disposed) return;
          // Tag the signal with the generation live at emission: a
          // successor switch starts a new generation, so a late signal
          // from the file it replaced can never ready its card.
          if (ready) {
            _readyGeneration = _generation;
            _framesReadyPath = _generationPath;
          } else if (_readyGeneration == _generation) {
            _readyGeneration = 0;
            // The carried frames half goes too, when it is this
            // generation's path: a later same-path seek must earn a
            // fresh frames signal, not inherit from a dead signal.
            if (_framesReadyPath == _generationPath) _framesReadyPath = null;
          }
          _syncReady();
        }, onError: (Object _) {});
      }
      return created;
    } catch (_) {
      return null;
    }
  }

  /// Opens [path] for [token] — or, when the hover engine already has
  /// that file loaded, seeks inside it instead of re-opening it.
  /// Switches run one at a time in call order; the returned future
  /// completes when this token's switch settles.
  Future<void> openFor(
    Object token,
    String path, {
    required Duration startAt,
    Duration? endAt,
    required bool playing,
  }) {
    _pendingTokens.add(token);
    final run = _queue.then(
      (_) => _openFor(
        token,
        path,
        startAt: startAt,
        endAt: endAt,
        playing: playing,
      ),
    );
    _queue = run.then((_) {}, onError: (Object _) {});
    unawaited(
      run.then(
        (_) => _pendingTokens.remove(token),
        onError: (Object _) => _pendingTokens.remove(token),
      ),
    );
    return run;
  }

  Future<void> _openFor(
    Object token,
    String path, {
    required Duration startAt,
    Duration? endAt,
    required bool playing,
  }) async {
    final engine = _engine;
    if (engine == null || _disposed) {
      _retiredTokens.remove(token);
      return;
    }
    // The hover ended while this switch queued behind another: the
    // engine is never opened for a token nobody holds any more.
    if (_retiredTokens.remove(token)) return;
    final generation = ++_generation;
    _setCurrent(token);
    // Every switch starts unpresented, by construction: neither a
    // previous file's frames signal nor its still-presenting position
    // counts toward this generation. A same-path seek is the one
    // carrier of the frames half, and even it must re-earn the
    // position half at the new place.
    _generationPath = path;
    if (_loadedPath != path) _framesReadyPath = null;
    _readyGeneration = 0;
    _positionedGeneration = 0;
    _positionedAnchor = null;
    _generationStartAt = startAt;
    _openGeneration = 0;
    _syncReady();
    try {
      if (_loadedPath == path) {
        // Already presenting this file: seek inside it. The texture
        // keeps showing the pre-seek position until the seek presents,
        // so this generation earns readiness from the first position
        // after the seek completes (see [notePosition]).
        await engine.seek(startAt);
        if (_disposed || !isCurrent(token)) return;
        await engine.setPlaying(playing);
        if (generation == _generation) _openGeneration = generation;
      } else {
        try {
          // Await video-output creation before the first load: opening
          // before the native controller subscribes loses the first
          // video-params event and the texture never sizes (cold start).
          if (engine is FramesReadyPlayback) await engine.prepare();
          await engine.open(
            path,
            startAt: startAt,
            endAt: endAt,
            playing: playing,
          );
        } catch (_) {
          if (!_disposed && generation == _generation) {
            _loadedPath = null;
            _readyGeneration = 0;
            _syncReady();
          }
          rethrow;
        }
        if (_disposed) return;
        // Only a successful open still on the live generation claims
        // the path as loaded: a failed open never claims (next hover
        // retries as an open, never a seek), and disposal moves the
        // generation on so a post-dispose completion claims nothing.
        // The guard is generation-only: a token retired mid-open
        // still claims, because its generation is live and the file
        // did load — the next hover then seeks inside it instead of
        // re-opening, and the completion pauses an idle engine below
        // so it is never left playing unseen.
        if (generation == _generation) {
          _loadedPath = path;
          _openGeneration = generation;
        }
        if (!isCurrent(token)) pauseIfIdle();
      }
    } finally {
      _retiredTokens.remove(token);
    }
  }

  /// Ends [token]'s hover: pauses the engine if it still owns it. The
  /// hero runs on its own engine and is never touched by hover state.
  void stopFor(Object token) {
    // Retire the token only while its switch is still pending, so a
    // queued switch for a hover that already ended never opens. A
    // token whose switch settled has nothing to suppress, and
    // retiring it would only accumulate dead tokens.
    if (_pendingTokens.contains(token)) _retiredTokens.add(token);
    if (!identical(_currentToken, token)) return;
    _setCurrent(null);
    final engine = _engine;
    if (engine != null) unawaited(engine.setPlaying(false));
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
    _generation++;
    _readyGeneration = 0;
    _positionedGeneration = 0;
    _positionedAnchor = null;
    _openGeneration = 0;
    _retiredTokens.clear();
    _pendingTokens.clear();
    _syncReady();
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

  /// The anchor position for engines without a frames signal, so a
  /// load or seek-target announcement alone never fades the snippet
  /// in (see [_onPosition]).
  Duration? _fallbackAnchor;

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
        _fallbackAnchor = null;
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
      // controller's per-switch readiness (see [_onPosition] for the
      // position-only fallback). Listening to the notifier also catches
      // a presentation completed before this hover's post-open check.
      _framesListener = _onFramesChanged;
      controller.framesReadyForLoaded.addListener(_framesListener!);
    }
    setState(() {
      _ready = false;
      _failed = false;
      _looping = false;
      _fallbackAnchor = null;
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
          // Reflect any presentation this switch already earned while
          // its open or seek was in flight.
          if (engine is FramesReadyPlayback) {
            _ready = controller.isReadyFor(token);
          }
        });
      }
    } else {
      controller.pauseIfIdle();
    }
  }

  /// This switch is ready (controller state): the one signal that may
  /// fade the snippet in. The frames signal alone never does for
  /// capable engines — it fires at track load, while the shared
  /// texture can still hold the previous file's last frame. The
  /// position half likewise never counts a load or seek-target
  /// announcement: it lands only when playback advances past the
  /// switch target (see [HoverPreviewController.notePosition]).
  /// Whenever readiness completes, however late, fade in.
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
        !controller.isReadyFor(token) ||
        !_isCurrent(playback, token)) {
      return;
    }
    setState(() => _ready = true);
  }

  void _onPosition(HeroPreviewPlayback source, Object token, Duration at) {
    if (!mounted || _failed || !_isCurrent(source, token)) return;
    if (source is FramesReadyPlayback) {
      // A playback position is this switch's half of its readiness:
      // record it, and fade in if the frames half already landed.
      widget.controller?.notePosition(token, at);
      final controller = widget.controller;
      if (!_ready && controller != null && controller.isReadyFor(token)) {
        setState(() => _ready = true);
      }
    } else if (!_ready && at >= _startAt) {
      // No frame signal on this engine: the same advance-past-the-
      // target rule, kept locally — a load or seek-target
      // announcement alone never fades the snippet in.
      final anchor = _fallbackAnchor;
      if (anchor == null || at < anchor) {
        _fallbackAnchor = at;
      } else if (at > anchor) {
        setState(() => _ready = true);
      }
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
    _fallbackAnchor = null;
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
      // Explicit, not defer: an inner InkWell's resolved cursor can be
      // basic and would otherwise win over an outer click region.
      cursor: SystemMouseCursors.click,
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
