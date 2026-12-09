import 'dart:async';

import 'package:learnflex/core/state/app_cubit.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';
import 'package:learnflex/features/player/presentation/cubit/controls_state.dart';

/// The player's window and its floating controls: fullscreen, the A-B loop, and
/// the control bar's own hiding.
///
/// Fullscreen is the window's, not a route's, so the whole Cinema Glass layout
/// goes fullscreen with the video. The loop is mpv's own, which is why it is
/// written to the engine rather than kept here alone.
class ControlsCubit extends AppCubit<ControlsState> {
  /// [hideAfter] is [defaultHideAfter]; a test drives it shorter.
  ControlsCubit(this._player, {this.hideAfter = defaultHideAfter})
    : super(const ControlsState());

  /// How long the control bar stays on screen after the pointer stops moving
  /// while fullscreen.
  static const defaultHideAfter = Duration(seconds: 3);

  final VideoPlayerRepository _player;

  /// How long the bar waits before hiding itself, once the pointer has rested.
  final Duration hideAfter;

  Timer? _hide;

  /// The pointer moved: the control bar comes back, and in fullscreen it is
  /// asked to leave again in [hideAfter].
  void wake() {
    if (isClosed) return;
    _hide?.cancel();
    if (!state.visible) emit(state.copyWith(visible: true));
    if (!state.fullscreen) return;
    _hide = Timer(hideAfter, () {
      if (!isClosed && state.fullscreen && !state.overBar) {
        emit(state.copyWith(visible: false));
      }
    });
  }

  /// The pointer entered or left the control bar. Leaving it asks the bar to
  /// hide again straight away rather than waiting for the next move.
  void over(bool over) {
    emit(state.copyWith(overBar: over));
    if (!over) wake();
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

  @override
  Future<void> close() {
    _hide?.cancel();
    return super.close();
  }
}
