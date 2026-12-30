import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_video_player.dart';

/// The app window, as window_manager answers for it: what it really is in
/// fullscreen, asked of the window itself rather than assumed.
class FakeWindow {
  FakeWindow() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          switch (call.method) {
            case 'isFullScreen':
              return fullscreen;
            case 'setFullScreen':
              fullscreen = (call.arguments as Map)['isFullScreen'] as bool;
              return true;
            default:
              return null;
          }
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, null),
    );
  }

  static const _channel = MethodChannel('window_manager');

  /// Whether the window really is fullscreen.
  bool fullscreen = false;
}

/// An engine whose fullscreen goes where the real one goes: the app window.
class WindowedPlayer extends FakeVideoPlayer {
  WindowedPlayer(this._window);

  final FakeWindow _window;

  @override
  Future<void> setFullscreen(bool fullscreen) async {
    _window.fullscreen = fullscreen;
    await super.setFullscreen(fullscreen);
  }
}
