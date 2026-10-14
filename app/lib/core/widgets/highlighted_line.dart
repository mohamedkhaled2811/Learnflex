import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';

/// The sentence with [term] drawn in the expression color.
class HighlightedLine extends StatelessWidget {
  const HighlightedLine({
    super.key,
    required this.sentence,
    required this.term,
    this.style,
    this.textAlign = TextAlign.start,
  });

  final String sentence;
  final String term;

  /// The line's own style. The default is the size a sentence is read at.
  final TextStyle? style;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final style = this.style ?? AppTextStyles.sized(AppFontSize.s17);
    final text = sentence.replaceAll('\n', ' ');
    final at = text.toLowerCase().indexOf(term.toLowerCase());
    if (at < 0) return Text(text, style: style, textAlign: textAlign);
    return Text.rich(
      textAlign: textAlign,
      TextSpan(
        style: style,
        children: [
          TextSpan(text: text.substring(0, at)),
          TextSpan(
            text: text.substring(at, at + term.length),
            style: AppTextStyles.semiBold(color: ColorManager.expression),
          ),
          TextSpan(text: text.substring(at + term.length)),
        ],
      ),
    );
  }
}
