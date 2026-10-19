import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';

/// One clickable word of a subtitle line, drawn in [style]. The word under the
/// pointer turns to the accent colour; the line draws the outline of a picked
/// word around it.
///
/// The word only reports the pointer: [onPress] when a click or a drag starts on
/// it, [onReach] when the pointer comes over it. The line decides what that was.
class SubtitleWord extends StatefulWidget {
  const SubtitleWord({
    super.key,
    required this.text,
    required this.style,
    required this.onPress,
    required this.onReach,
  });

  final String text;
  final TextStyle style;
  final VoidCallback onPress;
  final VoidCallback onReach;

  @override
  State<SubtitleWord> createState() => _SubtitleWordState();
}

class _SubtitleWordState extends State<SubtitleWord> {
  bool hover = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.click,
    onEnter: (_) {
      setState(() => hover = true);
      widget.onReach();
    },
    onExit: (_) => setState(() => hover = false),
    child: Listener(
      onPointerDown: (e) {
        if (e.buttons == kPrimaryButton) widget.onPress();
      },
      child: Text(
        widget.text,
        style: hover
            ? widget.style.copyWith(color: ColorManager.accentSoft)
            : widget.style,
      ),
    ),
  );
}
