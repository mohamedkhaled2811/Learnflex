/// What the Material theme says, and — more usefully — what it is held *not* to say.
///
/// ARCH-061 asked for the components that are styled to carry their style in `ThemeData`
/// instead of at the call site. Most of that issue turned out to be an argument for adding
/// nothing, and the arguments are worth keeping, because each one is a trap that looks like a
/// tidy-up: a global value that cannot serve every surface it would reach.
///
/// - **No `dialogTheme`.** In Flutter 3.47 `Dialog` and `AlertDialog` share
///   `dialogTheme.backgroundColor`; there is no separate `alertDialogTheme` to pin. The app's
///   three dialogs are a transparent wrapper round a frosted plate, while its four
///   `AlertDialog`s want a solid surface, because nothing blurs what is behind them. One
///   field cannot be both, so the colour stays on each call site and the theme keeps out of it.
/// - **No `progressIndicatorTheme`.** The eight `LinearProgressIndicator`s want four
///   different thicknesses — `AppScale.s2`, `s3`, `s4` and the 4 px default — so one
///   `linearMinHeight` would flatten five of them. A restyle wearing a refactor's clothes.
/// - **No `inputDecorationTheme`.** The ask field wants no border; the settings and profile
///   fields want Material's outline; two more want `InputDecoration.collapsed`. One `border`
///   cannot serve four answers.
/// - **No `chipTheme` or `tooltipTheme`.** Nothing to lift: the chips pass only `label`,
///   `selected`, `onSelected` and `onDeleted`, and the tooltips carry no style, padding,
///   decoration or duration. Adding either would be a hand-copy of Material's defaults —
///   a value-change risk with no upside.
///
/// The first test holds the two values the theme does name. The second holds an `AlertDialog`
/// to the surface it renders today, which is what makes the first omission above a decision
/// rather than an oversight. The last two compare the surfaces the issue left alone against
/// Material's own dark values, so adding one of them later fails the build instead of
/// arriving quietly.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/theme_manager.dart';

void main() {
  test('the theme names the menus', () {
    final theme = cinemaGlassTheme();

    // Menus get no backdrop blur, so the glass fill would let the video through.
    expect(theme.popupMenuTheme.color, ColorManager.menuSurface);
    expect(theme.canvasColor, ColorManager.menuSurface);
  });

  test(
    'the theme keeps out of the dialogs, because AlertDialog shares the field',
    () {
      expect(
        cinemaGlassTheme().dialogTheme.backgroundColor,
        isNull,
        reason:
            'Dialog and AlertDialog share dialogTheme.backgroundColor, and this app needs '
            'them to differ — the Dialogs are a transparent wrapper, the AlertDialogs are not. '
            'Set the colour on the Dialog call sites instead.',
      );
    },
  );

  testWidgets('an alert dialog keeps the surface it renders today', (
    tester,
  ) async {
    final theme = cinemaGlassTheme();
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: AlertDialog(
          title: const Text('title'),
          content: const Text('body'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final surface = tester
        .widget<Material>(
          find
              .descendant(
                of: find.byType(Dialog),
                matching: find.byType(Material),
              )
              .first,
        )
        .color;

    expect(
      surface,
      theme.colorScheme.surfaceContainerHigh,
      reason:
          'the theme leaves AlertDialog on Material\'s surface; the notes, known-words, '
          'export and film-picker dialogs set the solid menu surface themselves.',
    );
  });

  test('the surfaces ARCH-061 left alone still resolve to Material\'s', () {
    final base = ThemeData(brightness: Brightness.dark);
    final theme = cinemaGlassTheme();

    expect(
      theme.chipTheme.labelStyle,
      base.chipTheme.labelStyle,
      reason: 'nothing to lift from the chips — see the library doc comment',
    );
    expect(theme.chipTheme.padding, base.chipTheme.padding);
    expect(theme.chipTheme.side, base.chipTheme.side);
    expect(theme.chipTheme.shape, base.chipTheme.shape);
    expect(theme.tooltipTheme, base.tooltipTheme);
    expect(theme.dividerTheme, base.dividerTheme);
    expect(theme.inputDecorationTheme.border, base.inputDecorationTheme.border);
  });
}
