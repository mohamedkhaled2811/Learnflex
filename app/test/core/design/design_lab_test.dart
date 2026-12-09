import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/lab/design_lab.dart';
import 'package:learnflex/core/design/lab/design_lab_panel.dart';
import 'package:learnflex/core/design/lab/lab_color_picker.dart';
import 'package:learnflex/core/design/lab/lab_palettes.dart';
import 'package:learnflex/core/design/theme_manager.dart';
import 'package:learnflex/core/widgets/glass.dart';

/// The design lab is a temporary tool; this keeps its panel laid out and its
/// picks reaching the app while it exists.
void main() {
  Future<void> pumpPanel(
    WidgetTester tester, {
    Size size = const Size(1600, 1000),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    DesignLab.open();
    await tester.pumpWidget(
      MaterialApp(
        theme: cinemaGlassTheme(),
        home: const Scaffold(
          body: Stack(children: [Positioned.fill(child: DesignLabOverlay())]),
        ),
      ),
    );
  }

  testWidgets('the panel lays out at every option', (tester) async {
    await pumpPanel(tester);
    for (final background in LabBackgrounds.all) {
      DesignLab.selectBackground(background);
      await tester.pump();
    }
    for (final theme in LabThemes.all) {
      DesignLab.selectTheme(theme);
      await tester.pump();
    }
  });

  testWidgets('the panel still lays out in a small window', (tester) async {
    await pumpPanel(tester, size: const Size(800, 600));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a picked background reaches the backdrop', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: cinemaGlassTheme(),
        home: const Scaffold(body: Backdrop(child: SizedBox.expand())),
      ),
    );
    DesignLab.selectBackground(LabBackgrounds.midnight);
    await tester.pump();
    final painted = tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .where(
          (box) =>
              box.decoration is BoxDecoration &&
              (box.decoration as BoxDecoration).color ==
                  LabBackgrounds.midnight.color,
        );
    expect(painted, isNotEmpty);
    DesignLab.reset();
  });

  testWidgets('picking a theme recolours the preview and the app', (
    tester,
  ) async {
    addTearDown(DesignLab.reset);
    await pumpPanel(tester);
    bool showing(Color color) => tester
        .widgetList<Container>(find.byType(Container))
        .any(
          (c) =>
              c.decoration is BoxDecoration &&
              (c.decoration as BoxDecoration).color == color,
        );
    expect(showing(LabThemes.violet.accent), isTrue);
    await tester.tap(find.text('Emerald'));
    await tester.pump();
    expect(showing(LabThemes.emerald.accent), isTrue);
    expect(ColorManager.accent, LabThemes.emerald.accent);
  });

  testWidgets('custom colours seed from the current picks', (tester) async {
    addTearDown(DesignLab.reset);
    await pumpPanel(tester);
    DesignLab.selectBackground(LabBackgrounds.ink);
    await tester.pump();

    await tester.tap(find.text('Custom').first);
    await tester.pump();
    expect(DesignLab.current.background.name, 'Custom');
    expect(DesignLab.current.background.color, LabBackgrounds.ink.color);
    expect(find.byType(LabColorPicker), findsOneWidget);

    await tester.tap(find.text('Custom').last);
    await tester.pump();
    expect(DesignLab.current.theme.name, 'Custom');
    expect(DesignLab.current.theme.accent, LabThemes.violet.accent);
    // The tones beside the accent stand where violet left them.
    expect(DesignLab.current.theme.accentSoft, LabThemes.violet.accentSoft);
    expect(find.byType(LabColorPicker), findsNWidgets(2));
  });

  test('a theme grown from white takes a dark label, and the reverse', () {
    expect(
      labThemeFromAccent(const Color(0xFFFFFFFF)).onAccent,
      const Color(0xFF000000),
    );
    expect(
      labThemeFromAccent(const Color(0xFF000000)).onAccent,
      const Color(0xFFFFFFFF),
    );
  });
}
