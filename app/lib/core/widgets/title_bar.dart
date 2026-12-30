import 'dart:io';

import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/motion_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/paths/asset_paths.dart';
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

/// Whether the app's own title bar is drawn. A screen that gives the whole
/// window to its own picture — the player — turns it off while its chrome is
/// idle, so the bar does not stay above a picture that has nothing else
/// around it. The bar keeps its height while it is off, so the screen below
/// does not jump, and it takes the app's own background so nothing of the
/// window shows above the picture.
final titleBarShown = ValueNotifier<bool>(true);

/// The app's own title bar, above every screen: drag to move, double-click to
/// maximize, and the window buttons. Gone in fullscreen, and faded out while
/// [titleBarShown] says a screen is showing the picture alone.
class TitleBar extends StatefulWidget {
  const TitleBar({super.key});

  @override
  State<TitleBar> createState() => _TitleBarState();
}

class _TitleBarState extends State<TitleBar> with WindowListener {
  /// Whether the window really is fullscreen: the bar goes with it, and comes
  /// back only when the window says it has.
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
  void onWindowEnterFullScreen() => _takeWindowFullscreen();

  @override
  void onWindowLeaveFullScreen() => _takeWindowFullscreen();

  /// Takes the window's word for it, so an event that no longer matches the
  /// window cannot leave the bar away while the window is framed again.
  Future<void> _takeWindowFullscreen() async {
    final bool fullscreen;
    try {
      fullscreen = await windowManager.isFullScreen();
    } catch (_) {
      return;
    }
    if (!mounted) return;
    setState(() => this.fullscreen = fullscreen);
  }

  @override
  Widget build(BuildContext context) => fullscreen
      ? const SizedBox.shrink()
      : ValueListenableBuilder<bool>(
          valueListenable: titleBarShown,
          builder: (context, shown, child) => ColoredBox(
            color: ColorManager.bg,
            child: SizedBox(
              height: kWindowCaptionHeight,
              child: AnimatedOpacity(
                opacity: shown ? 1 : 0,
                duration: AppMotion.quick,
                child: IgnorePointer(ignoring: !shown, child: child),
              ),
            ),
          ),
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
