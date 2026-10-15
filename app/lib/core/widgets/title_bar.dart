import 'dart:io';

import 'package:flutter/material.dart';
import 'package:learnflex/core/design/assets_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/widgets/logo_mark.dart';
import 'package:window_manager/window_manager.dart';

/// macOS keeps its own title bar: its traffic lights sit inside the window anyway.
final hasCustomTitleBar = !Platform.isMacOS;

/// Hides the system title bar, before the first frame, so [TitleBar] takes its place.
/// Also gives the Linux window its icon; Windows and macOS take theirs from the build.
Future<void> hideSystemTitleBar() async {
  if (!hasCustomTitleBar) return;
  await windowManager.ensureInitialized();
  await windowManager.setTitleBarStyle(TitleBarStyle.hidden);
  if (Platform.isLinux) await windowManager.setIcon(AssetPath.appIconPng);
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
      : SizedBox(
          height: kWindowCaptionHeight,
          // Above every screen's Scaffold, so the text needs its own Material,
          // or it gets Flutter's yellow "no Material" underline.
          child: Material(
            type: MaterialType.transparency,
            child: Stack(
              children: [
                const WindowCaption(
                  brightness: Brightness.dark,
                  backgroundColor: ColorManager.bg,
                ),
                // Centered over the whole bar; ignores the pointer so the bar still drags.
                IgnorePointer(
                  child: Center(
                    child: Wordmark(
                      markSize: AppSize.logoMark,
                      style: AppTextStyles.sized(
                        AppFontSize.s14,
                        color: ColorManager.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
}
