import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/review/data/review_api_repository.dart';
import 'package:learnflex/features/review/presentation/cubit/review_cubit.dart';
import 'package:learnflex/features/review/presentation/review_intervals.dart';
import 'package:learnflex/features/review/presentation/review_screen.dart';
import 'package:mocktail/mocktail.dart';

class FakeSidecar extends Mock implements SidecarClient {}

Map<String, dynamic> entry(int id, String term, {String media = 'm1'}) => {
  'id': id,
  'term': term,
  'lemma': term,
  'lang': 'en',
  'kind': 'word',
  'translation': 'متهوّر',
  'explanation': 'Doing something dangerous.',
  'ipa': null,
  'sentence': 'That was $term, and you know it.',
  'notes': null,
  'status': 'learning',
  'media_id': media,
  'media_title': media == 'm1' ? 'Heat' : 'Ronin',
  'media_path': '/films/heat.mkv',
  // No file, so the clip player is never started.
  'file_exists': false,
  'start_ms': 1000,
  'end_ms': 3000,
  'offset_ms': 0,
  'due_at': null,
  'created_at': 1791900000,
};

/// Whether the widget [finder] finds is flagged as a semantics heading.
bool isSemanticsHeader(WidgetTester tester, Finder finder) =>
    tester.getSemantics(finder).getSemanticsData().flagsCollection.isHeader;

void main() {
  late FakeSidecar sidecar;

  setUp(() {
    sidecar = FakeSidecar();
    when(() => sidecar.send(any(), any(), any())).thenAnswer((i) async {
      final path = i.positionalArguments[1] as String;
      if (path.startsWith('/review/due')) {
        return {
          'due_count': 2,
          'entries': [entry(1, 'reckless'), entry(2, 'bail')],
        };
      }
      if (path == '/review/1') return entry(1, 'reckless');
      if (path.startsWith('/review/1/preview')) {
        return {'again': 600, 'hard': 86400, 'good': 259200, 'easy': 777600};
      }
      return <String, dynamic>{};
    });
  });

  Future<void> pump(
    WidgetTester tester, {
    bool active = true,
    bool embedded = false,
  }) async {
    tester.view
      ..physicalSize = const Size(1400, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => ReviewCubit(ReviewApiRepository(sidecar))..load(),
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ReviewScreen(
            nativeRtl: true,
            embedded: embedded,
            active: active,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('review: Space turns the clip, Enter shows the answer, 3 grades '
      'Good', (tester) async {
    await pump(tester);
    expect(find.text('REVIEW · 1 OF 2'), findsOneWidget);
    // Space is the clip's, never the card's: the answer stays covered.
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(find.text('Show answer  (Enter)'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    // The Good button's interval, from the preview above.
    expect(find.text('3 days'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
    await tester.pumpAndSettle();
    verify(() => sidecar.send('POST', '/review/1', {'rating': 'good'}))
        .called(1);
    expect(find.text('REVIEW · 2 OF 2'), findsOneWidget);
  });

  testWidgets('the film title is a semantics heading', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);

    expect(isSemanticsHeader(tester, find.text('Heat')), isTrue);
    semantics.dispose();
  });

  testWidgets('an offstage review tab takes no keys', (tester) async {
    await pump(tester, active: false, embedded: true);
    expect(find.text('REVIEW · 1 OF 2'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await tester.pumpAndSettle();
    expect(find.text('Show answer  (Enter)'), findsOneWidget);
    expect(find.text('REVIEW · 1 OF 2'), findsOneWidget);
  });

  testWidgets("the film's words are down the side, the next film below", (
    tester,
  ) async {
    when(() => sidecar.send('GET', any())).thenAnswer((i) async {
      final path = i.positionalArguments[1] as String;
      if (path.startsWith('/review/due')) {
        return {
          'due_count': 3,
          'entries': [
            entry(1, 'reckless'),
            entry(2, 'bail'),
            entry(3, 'heard', media: 'm2'),
          ],
        };
      }
      return <String, dynamic>{};
    });
    await pump(tester);

    expect(find.text('DUE IN THIS VIDEO · 2'), findsOneWidget);
    expect(find.text('word 1 of 2 from this video'), findsOneWidget);
    expect(find.text('Ronin'), findsOneWidget);

    // The timeline opens the word it names.
    await tester.tap(find.text('bail').first);
    await tester.pumpAndSettle();
    expect(find.text('word 2 of 2 from this video'), findsOneWidget);

    await tester.tap(find.byTooltip('Next video'));
    await tester.pumpAndSettle();
    expect(find.text('DUE IN THIS VIDEO · 1'), findsOneWidget);
    expect(find.text('Ronin'), findsOneWidget);
  });

  test('intervals read like a person would say them', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(interval(l10n, 20), '<1 min');
    expect(interval(l10n, 600), '10 min');
    expect(interval(l10n, 7200), '2 h');
    expect(interval(l10n, 86400), '1 day');
    expect(interval(l10n, 259200), '3 days');
    expect(interval(l10n, 86400 * 90), '3 mo');
  });
}
