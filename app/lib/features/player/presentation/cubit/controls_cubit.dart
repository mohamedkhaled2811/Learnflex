import 'dart:async';

import 'package:learnflex/core/state/app_cubit.dart';
import 'package:learnflex/features/player/domain/entities/playback_snapshot.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';
import 'package:learnflex/features/player/presentation/cubit/controls_state.dart';

/// The player's window and its floating controls: fullscreen, the A-B loop, and
/// the chrome's own hiding.
///
/// The chrome — everything but the video — hides itself after [hideAfter] with
/// no pointer movement and no key press, but only while the engine is playing.
/// Pausing brings it back and keeps it there; resuming starts the wait again.
/// The pointer resting over the control bar itself also keeps it.
///
/// Fullscreen is the window's, not a route's, so the whole Cinema Glass layout
/// goes fullscreen with the video. The state follows the window: a window that
/// is put in or out of fullscreen by anything other than this cubit is told to
/// it with [syncWindowFullscreen]. The loop is mpv's own, which is why it is
/// written to the engine rather than kept here alone.
class ControlsCubit extends AppCubit<ControlsState> {
  /// [hideAfter] is [defaultHideAfter]; a test drives it shorter.
  ControlsCubit(this._player, {this.hideAfter = defaultHideAfter})
    : super(const ControlsState()) {
    _playback = _player.state.listen(
      (snapshot) => setPlaying(snapshot.playing),
    );
    if (_player.now.playing) setPlaying(true);
  }

  /// How long the chrome stays on screen after the last activity while the
  /// video is playing.
  static const defaultHideAfter = Duration(seconds: 3);

  final VideoPlayerRepository _player;

  /// How long the chrome waits before hiding itself, once nobody is active.
  final Duration hideAfter;

  late final StreamSubscription<PlaybackSnapshot> _playback;

  Timer? _hide;

  /// The window's own fullscreen, as the engine last confirmed it: where the
  /// state goes back to when a request is refused.
  bool _windowFullscreen = false;

  /// Pointer movement: the chrome comes back, and while playing it is asked to
  /// leave again in [hideAfter].
  void wake() => _activity();

  /// A key was pressed: the same showing and restart as [wake].
  void onKeyPressed() => _activity();

  /// Playback started or stopped: stopping shows the chrome and cancels the
  /// wait, starting shows it and starts the wait. Saying the thing already
  /// standing changes nothing, so the engine reporting the same state again
  /// (a volume change, say) does not restart the wait.
  void setPlaying(bool playing) {
    if (isClosed || state.playing == playing) return;
    _cancelHide();
    if (playing) {
      emit(state.copyWith(playing: true, visible: true));
      _armHide();
    } else {
      emit(state.copyWith(playing: false, visible: true));
    }
  }

  /// The pointer entered or left the control bar. Entering it cancels the
  /// wait; leaving it asks the chrome to hide again after [hideAfter] rather
  /// than waiting for the next move.
  void over(bool over) {
    if (isClosed) return;
    if (over) {
      _cancelHide();
      if (!state.overBar) emit(state.copyWith(overBar: true));
    } else {
      if (state.overBar) emit(state.copyWith(overBar: false));
      _activity();
    }
  }

  /// Turns the window's fullscreen on or off (a double-click on the video, the
  /// `F` key and the button).
  Future<void> toggleFullscreen() async {
    if (isClosed) return;
    await _askFullscreen(!state.fullscreen);
  }

  /// Leaves fullscreen, for Escape. Answers whether it had any to leave.
  Future<bool> leaveFullscreen() async {
    if (isClosed || !state.fullscreen) return false;
    await _askFullscreen(false);
    return true;
  }

  /// The window entered or left fullscreen by a route other than this cubit —
  /// the OS's own key, or the window manager. The state takes the window's
  /// word, the engine is asked for nothing, and the change counts as activity.
  void syncWindowFullscreen(bool fullscreen) {
    if (isClosed) return;
    _windowFullscreen = fullscreen;
    if (state.fullscreen != fullscreen) {
      emit(state.copyWith(fullscreen: fullscreen));
    }
    _activity();
  }

  /// Asks the engine for [fullscreen] and reports it as the window's. The
  /// state moves at once so the chrome answers the request; if the engine
  /// refuses, the state falls back to what the window is.
  Future<void> _askFullscreen(bool fullscreen) async {
    _cancelHide();
    if (state.fullscreen != fullscreen) {
      emit(state.copyWith(fullscreen: fullscreen));
    }
    try {
      await _player.setFullscreen(fullscreen);
      _windowFullscreen = fullscreen;
    } catch (_) {
      if (!isClosed) emit(state.copyWith(fullscreen: _windowFullscreen));
    }
    _activity();
  }

  /// A press of the A-B button: A, then B, then clear.
  void cycleLoop() {
    final next = state.loop.keyNext(_player.positionNow);
    emit(state.copyWith(loop: next));
    unawaited(_player.setLoop(next));
  }

  void _activity() {
    if (isClosed) return;
    _cancelHide();
    if (!state.visible) emit(state.copyWith(visible: true));
    _armHide();
  }

  /// Starts the one hide wait, if the chrome is allowed to leave: playing, and
  /// the pointer not over the bar. Any wait already running is cancelled
  /// first, so there is never more than one.
  void _armHide() {
    _cancelHide();
    if (isClosed || !state.playing || state.overBar) return;
    _hide = Timer(hideAfter, () {
      _hide = null;
      if (isClosed || !state.playing || state.overBar) return;
      emit(state.copyWith(visible: false));
    });
  }

  void _cancelHide() {
    _hide?.cancel();
    _hide = null;
  }

  @override
  Future<void> close() async {
    _cancelHide();
    await _playback.cancel();
    await super.close();
  }
}
