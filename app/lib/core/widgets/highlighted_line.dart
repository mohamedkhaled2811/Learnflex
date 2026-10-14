import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/typography_manager.dart';

/// The sentence with [term] drawn in the expression color.
class HighlightedLine extends StatelessWidget {
  const HighlightedLine({
    super.key,
    required this.sentence,
    required this.term,
    this.style = const TextStyle(fontSize: AppFontSize.s17),
    this.textAlign = TextAlign.start,
  });

  final String sentence;
  final String term;
  final TextStyle style;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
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
            style: const TextStyle(
              color: ColorManager.expression,
              fontWeight: FontWeight.w600,
            ),
          ),
          TextSpan(text: text.substring(at + term.length)),
        ],
      ),
    );
  }
}
