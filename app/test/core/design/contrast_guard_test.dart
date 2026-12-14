/// The shipped token pairs that carry text must stay readable: WCAG AA wants
/// 4.5:1 for normal text. These are the pairs the theme and the widgets
/// actually put together — the soft accent the plain buttons and labels are
/// drawn in, the white label on the accent fill, and the body greys on the
/// dark grounds (the glass blended over the background included).
///
/// Scoped to the default shipped tokens: a design-lab reseat at runtime is a
/// lab choice, not a shipped pairing.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/lab/lab_palettes.dart';
import 'package:learnflex/core/design/theme_manager.dart';

/// WCAG AA contrast for normal text.
const _minimumTextContrast = 4.5;

void main() {
  final glassOverBg = Color.alphaBlend(ColorManager.glass, ColorManager.bg);

  final pairs = <(String, Color, Color)>[
    ('accentSoft on bg', ColorManager.accentSoft, ColorManager.bg),
    (
      'accentSoft on menuSurface',
      ColorManager.accentSoft,
      ColorManager.menuSurface,
    ),
    ('accentSoft on glass over bg', ColorManager.accentSoft, glassOverBg),
    ('white on accent', ColorManager.white, ColorManager.accent),
    ('muted on bg', ColorManager.muted, ColorManager.bg),
    ('muted on glass over bg', ColorManager.muted, glassOverBg),
    ('text on bg', ColorManager.text, ColorManager.bg),
    ('progress on bg', ColorManager.progress, ColorManager.bg),
  ];

  for (final (name, foreground, background) in pairs) {
    test('$name reaches AA text contrast', () {
      final ratio = contrastRatio(foreground, background);
      expect(
        ratio,
        greaterThanOrEqualTo(_minimumTextContrast),
        reason:
            '$name is ${ratio.toStringAsFixed(3)}:1, needs '
            '$_minimumTextContrast:1',
      );
    });
  }

  test('the theme puts the passing tokens on the buttons', () {
    final theme = cinemaGlassTheme();

    expect(theme.colorScheme.onPrimary, ColorManager.white);

    final textForeground = theme.textButtonTheme.style?.foregroundColor
        ?.resolve({});
    expect(textForeground, ColorManager.accentSoft);

    final outlinedForeground = theme.outlinedButtonTheme.style?.foregroundColor
        ?.resolve({});
    expect(outlinedForeground, ColorManager.accentSoft);
  });
}
