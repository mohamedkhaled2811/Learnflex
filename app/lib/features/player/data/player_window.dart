import 'package:window_manager/window_manager.dart';

/// The app window's own fullscreen: the real OS one the player enters, and the
/// windowed state it returns to.
///
/// The window is owned by window_manager across the app (see
/// `core/widgets/title_bar.dart`), so fullscreen goes through the same owner:
/// entering removes the OS title bar and frame, and leaving restores the size
/// and maximized state the window had before.
class PlayerWindow {
  const PlayerWindow();

  Future<void> setFullscreen(bool fullscreen) async {
    await windowManager.ensureInitialized();
    await windowManager.setFullScreen(fullscreen);
  }
}
