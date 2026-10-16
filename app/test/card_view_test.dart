import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/card_view.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/l10n/app_localizations.dart';

void main() {
  Future<void> pump(WidgetTester tester, Map<String, dynamic> card) =>
      tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: WordCard(
              cue: Cue(0, Duration.zero, const Duration(seconds: 1), 'x'),
              word: 'reckless',
              card: card,
              error: null,
              nativeRtl: true,
              onReplay: () {},
              onRetry: () {},
              onAskMore: () {},
              onSave: () {},
              saved: card['saved'] == true,
            ),
          ),
        ),
      );

  testWidgets('a word already in the vocabulary shows Saved, not Save', (
    tester,
  ) async {
    await pump(tester, {'term': 'reckless', 'saved': true});
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Save'), findsNothing);
    final button = tester.widget<TextButton>(
      find.ancestor(of: find.text('Saved'), matching: find.byType(TextButton)),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('a new word offers Save', (tester) async {
    await pump(tester, {'term': 'reckless', 'saved': false});
    expect(find.text('Save'), findsOneWidget);
  });
}
