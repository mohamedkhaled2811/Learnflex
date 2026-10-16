import 'package:flutter/material.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/widgets/glass.dart';

/// Pills on a glass track, the picked one in the accent: the main navigation,
/// and the grid's filter with a count beside each label.
class GlassSegments extends StatelessWidget {
  const GlassSegments({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
    this.counts,
    this.semanticLabel,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  /// Shown dimmed after each label.
  final List<int>? counts;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    container: true,
    child: GlassPanel(
      radius: AppRadii.pill,
      padding: const EdgeInsets.all(AppScale.s4),
      child: Wrap(
        spacing: AppScale.s2,
        runSpacing: AppScale.s2,
        children: [
          for (var i = 0; i < labels.length; i++)
            Semantics(
              selected: i == selected,
              child: TextButton(
                onPressed: () => onChanged(i),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, AppScale.s36),
                  padding: const EdgeInsets.symmetric(horizontal: AppScale.s16),
                  shape: AppBorders.stadium,
                  backgroundColor: i == selected
                      ? ColorManager.accent
                      : ColorManager.transparent,
                  foregroundColor: i == selected
                      ? ColorManager.white
                      : ColorManager.muted,
                  overlayColor: ColorManager.white,
                  textStyle: AppTextStyles.semiBold(size: AppFontSize.s14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(labels[i]),
                    if (counts != null) ...[
                      const SizedBox(width: AppScale.s6),
                      Opacity(
                        opacity: AppOpacity.dim,
                        child: Text('${counts![i]}'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
