import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';

/// One clickable word of a subtitle line, drawn in [style]. A picked word stays
/// highlighted while playback moves on; the word under the pointer turns to the
/// accent colour.
///
/// The word only reports the pointer: [onPress] when a click or a drag starts on
/// it, [onReach] when the pointer comes over it. The line decides what that was.
class SubtitleWord extends StatefulWidget {
  const SubtitleWord({
    super.key,
    required this.text,
    required this.style,
    required this.selected,
    required this.onPress,
    required this.onReach,
  });

  final String text;
  final TextStyle style;
  final bool selected;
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
        style: widget.selected
            ? widget.style.copyWith(
                backgroundColor: ColorManager.accent.withValues(alpha: .55),
              )
            : hover
            ? widget.style.copyWith(color: ColorManager.accentSoft)
            : widget.style,
      ),
    ),
  );
}
