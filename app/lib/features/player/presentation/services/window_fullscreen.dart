import 'dart:async';

import 'package:learnflex/features/player/presentation/cubit/controls_cubit.dart';
import 'package:window_manager/window_manager.dart';

/// The window's fullscreen, asked of the window itself.
///
/// The controls hold what the player last asked the window for; only the window
/// knows what it really is. Every request goes through here, so the direction
/// asked for is the one the window still needs — a window put in or out of
/// fullscreen by the OS or the window manager answers the next `F`, the next
/// double-click and the next Escape — and the controls end on what the window
/// answered rather than on what was asked of it.
class WindowFullscreen with WindowListener {
  WindowFullscreen(this._controls);

  final ControlsCubit _controls;

  /// Starts hearing the window's own fullscreen changes: the ones the player
  /// did not ask for.
  void listen() => windowManager.addListener(this);

  /// Stops hearing them, when the player goes.
  void stop() => windowManager.removeListener(this);

  /// Takes the window's word for the controls' fullscreen. A window that
  /// cannot say what it is leaves them believing what they last asked for.
  Future<void> sync() async {
    final bool fullscreen;
    try {
      fullscreen = await windowManager.isFullScreen();
    } catch (_) {
      return;
    }
    _controls.syncWindowFullscreen(fullscreen);
  }

  /// Double-click, `F` and the button: the window turns over, whichever way it
  /// is now.
  Future<void> toggle() async {
    await sync();
    await _controls.toggleFullscreen();
    await sync();
  }

  /// Escape: the window goes back to the windowed window it was. Answers
  /// whether there was a fullscreen to leave.
  Future<bool> leave() async {
    await sync();
    final left = await _controls.leaveFullscreen();
    await sync();
    return left;
  }

  @override
  void onWindowEnterFullScreen() => unawaited(sync());

  @override
  void onWindowLeaveFullScreen() => unawaited(sync());
}
