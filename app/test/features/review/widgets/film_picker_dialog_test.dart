import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/review/presentation/widgets/film_picker_dialog.dart';

void main() {
  Future<List<String?>> pump(WidgetTester tester) async {
    final picked = <String?>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => picked.add(
              await showDialog<String>(
                context: context,
                builder: (_) => const FilmPickerDialog(
                  films: [
                    (
                      mediaId: 'm1',
                      title: 'Heat',
                      count: 5,
                      learning: 3,
                      due: 2,
                    ),
                    (
                      mediaId: 'm2',
                      title: 'Ronin',
                      count: 4,
                      learning: 0,
                      due: 0,
                    ),
                  ],
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return picked;
  }

  testWidgets('picking a film answers its id', (tester) async {
    final picked = await pump(tester);
    expect(find.text('5 saved · 3 learning'), findsOneWidget);
    expect(find.text('2 due'), findsOneWidget);

    await tester.tap(find.text('Heat'));
    await tester.pumpAndSettle();

    expect(picked, ['m1']);
  });

  testWidgets('a film with nothing left to learn cannot be picked', (
    tester,
  ) async {
    final picked = await pump(tester);
    expect(find.text('4 saved · all known'), findsOneWidget);

    await tester.tap(find.text('Ronin'));
    await tester.pumpAndSettle();

    expect(picked, isEmpty);
  });

  testWidgets('search narrows the films by title', (tester) async {
    await pump(tester);

    await tester.tap(find.byTooltip('Search videos'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ron');
    await tester.pumpAndSettle();
    expect(find.text('Heat'), findsNothing);
    expect(find.text('Ronin'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zz');
    await tester.pumpAndSettle();
    expect(find.text('No video matches “zz”.'), findsOneWidget);

    await tester.tap(find.byTooltip('Close search'));
    await tester.pumpAndSettle();
    expect(find.text('Heat'), findsOneWidget);
  });
}
