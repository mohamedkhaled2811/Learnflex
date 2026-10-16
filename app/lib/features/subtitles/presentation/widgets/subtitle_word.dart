import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';

/// One clickable word of a subtitle line, drawn in [style]. A picked word stays
/// highlighted while playback moves on; the word under the pointer turns to the
/// accent colour.
class SubtitleWord extends StatefulWidget {
  const SubtitleWord({
    super.key,
    required this.text,
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final TextStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<SubtitleWord> createState() => _SubtitleWordState();
}

class _SubtitleWordState extends State<SubtitleWord> {
  bool hover = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.click,
    onEnter: (_) => setState(() => hover = true),
    onExit: (_) => setState(() => hover = false),
    child: GestureDetector(
      onTap: widget.onTap,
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
