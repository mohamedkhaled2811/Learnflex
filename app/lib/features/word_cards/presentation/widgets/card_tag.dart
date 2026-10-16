import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';

/// One of the tags above a card's text: its kind, its register or its level.
class CardTag extends StatelessWidget {
  const CardTag(this.tag, {super.key});

  /// The value as the card carries it. An underscore reads as a space, so
  /// `phrasal_verb` is drawn as "phrasal verb".
  final String tag;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppScale.s8,
      vertical: AppScale.s2,
    ),
    decoration: BoxDecoration(
      color: ColorManager.expression.withValues(alpha: .15),
      borderRadius: BorderRadius.circular(AppRadii.pill),
    ),
    child: Text(
      tag.replaceAll('_', ' '),
      style: AppTextStyles.sized(
        AppFontSize.s12,
        color: ColorManager.expression,
      ),
    ),
  );
}
