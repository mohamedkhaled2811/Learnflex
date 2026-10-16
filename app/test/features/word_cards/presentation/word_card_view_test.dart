import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';
import 'package:learnflex/features/word_cards/presentation/widgets/word_card_view.dart';
import 'package:learnflex/l10n/app_localizations.dart';

void main() {
  Future<void> pump(WidgetTester tester, WordCard? card) => tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: WordCardView(
          cue: Cue(0, Duration.zero, const Duration(seconds: 1), 'x'),
          word: 'reckless',
          card: card,
          error: null,
          nativeRtl: true,
          onReplay: () {},
          onRetry: () {},
          onAskMore: () {},
          onSave: () {},
          saved: card?.saved == true,
        ),
      ),
    ),
  );

  testWidgets('a word already in the vocabulary shows Saved, not Save', (
    tester,
  ) async {
    await pump(
      tester,
      const WordCard(
        term: 'reckless',
        lemma: 'reckless',
        type: 'word',
        saved: true,
      ),
    );
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Save'), findsNothing);
    final button = tester.widget<TextButton>(
      find.ancestor(of: find.text('Saved'), matching: find.byType(TextButton)),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('a new word offers Save', (tester) async {
    await pump(
      tester,
      const WordCard(term: 'reckless', lemma: 'reckless', type: 'word'),
    );
    expect(find.text('Save'), findsOneWidget);
  });

  testWidgets('a card that is still being made says so', (tester) async {
    await pump(tester, null);
    expect(find.text('Making a card for “reckless”…'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets('the card shows the tags that say something', (tester) async {
    await pump(
      tester,
      const WordCard(
        term: 'pulled it off',
        lemma: 'pull',
        type: 'phrasal_verb',
        register: 'informal',
        difficulty: 'B2',
      ),
    );
    expect(find.text('phrasal verb'), findsOneWidget);
    expect(find.text('informal'), findsOneWidget);
    expect(find.text('B2'), findsOneWidget);
  });

  testWidgets('a plain word in a neutral register carries no tags', (
    tester,
  ) async {
    await pump(
      tester,
      const WordCard(
        term: 'reckless',
        lemma: 'reckless',
        type: 'word',
        register: 'neutral',
      ),
    );
    expect(find.text('word'), findsNothing);
    expect(find.text('neutral'), findsNothing);
  });
}
