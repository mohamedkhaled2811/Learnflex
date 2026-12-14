import 'dart:async';

import 'package:learnflex/core/state/app_cubit.dart';
import 'package:learnflex/features/player/domain/entities/playback_snapshot.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';
import 'package:learnflex/features/player/presentation/cubit/controls_state.dart';

/// The player's window and its floating controls: fullscreen, the A-B loop, and
/// the control bar's own hiding.
///
/// The bar hides itself after [hideAfter] with no pointer movement and no key
/// press, but only while the engine is playing. Pausing brings it back and
/// keeps it there; resuming starts the wait again. The pointer resting over
/// the bar itself also keeps it.
///
/// Fullscreen is the window's, not a route's, so the whole Cinema Glass layout
/// goes fullscreen with the video. The loop is mpv's own, which is why it is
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

  /// How long the control bar stays on screen after the last activity while
  /// the video is playing.
  static const defaultHideAfter = Duration(seconds: 3);

  final VideoPlayerRepository _player;

  /// How long the bar waits before hiding itself, once nobody is active.
  final Duration hideAfter;

  late final StreamSubscription<PlaybackSnapshot> _playback;

  Timer? _hide;

  /// The pointer moved: the control bar comes back, and while playing it is
  /// asked to leave again in [hideAfter].
  void wake() => _activity();

  /// A key was pressed: the same showing and restart as [wake].
  void onKeyPressed() => _activity();

  /// Playback started or stopped: stopping shows the bar and cancels the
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
  /// wait; leaving it asks the bar to hide again after [hideAfter] rather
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

  /// Turns the window's fullscreen on or off (the `F` key and the button).
  Future<void> toggleFullscreen() async {
    final fullscreen = !state.fullscreen;
    emit(state.copyWith(fullscreen: fullscreen));
    await _player.setFullscreen(fullscreen);
    wake();
  }

  /// Leaves fullscreen, for Escape. Answers whether it had any to leave.
  Future<bool> leaveFullscreen() async {
    if (!state.fullscreen) return false;
    await toggleFullscreen();
    return true;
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

  /// Starts the one hide wait, if the bar is allowed to leave: playing, and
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
