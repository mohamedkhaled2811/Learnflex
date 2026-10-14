import 'dart:io';

import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:window_manager/window_manager.dart';

/// macOS keeps its own title bar: its traffic lights sit inside the window anyway.
final hasCustomTitleBar = !Platform.isMacOS;

/// Hides the system title bar, before the first frame, so [TitleBar] takes its place.
Future<void> hideSystemTitleBar() async {
  if (!hasCustomTitleBar) return;
  await windowManager.ensureInitialized();
  await windowManager.setTitleBarStyle(TitleBarStyle.hidden);
}

/// The app's own title bar, above every screen: drag to move, double-click to
/// maximize, and the window buttons. Gone in fullscreen.
class TitleBar extends StatefulWidget {
  const TitleBar({super.key});

  @override
  State<TitleBar> createState() => _TitleBarState();
}

class _TitleBarState extends State<TitleBar> with WindowListener {
  bool fullscreen = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowEnterFullScreen() => setState(() => fullscreen = true);

  @override
  void onWindowLeaveFullScreen() => setState(() => fullscreen = false);

  @override
  Widget build(BuildContext context) => fullscreen
      ? const SizedBox.shrink()
      : const SizedBox(
          height: kWindowCaptionHeight,
          child: WindowCaption(
            brightness: Brightness.dark,
            backgroundColor: ColorManager.bg,
            title: Text('Learnflex'),
          ),
        );
}
