import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/gradient_manager.dart';

import 'design_lab.dart';

/// The app's gradient backdrop: near-black, glowing indigo at the top left and
/// plum at the bottom right.
class LabBackdropPaint extends StatelessWidget {
  const LabBackdropPaint({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(color: ColorManager.backdrop),
    child: DecoratedBox(
      decoration: const BoxDecoration(gradient: AppGradients.backdropIndigo),
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppGradients.backdropPlum),
        child: child,
      ),
    ),
  );
}

/// Paints the lab's picked background behind [child], and [gradient] while the
/// app's own gradient is kept.
class LabSurface extends StatelessWidget {
  const LabSurface({super.key, required this.gradient, required this.child});

  /// The backdrop drawn while the lab keeps the gradient.
  final Widget gradient;

  /// What the background sits behind.
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<DesignLabState>(
    valueListenable: DesignLab.state,
    builder: (context, lab, _) {
      final solid = lab.background.color;
      if (solid == null) return gradient;
      return DecoratedBox(
        decoration: BoxDecoration(color: solid),
        child: child,
      );
    },
  );
}
