import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/known_words_dialog.dart';
import 'package:learnflex/profile.dart';
import 'package:learnflex/review_screen.dart';
import 'package:learnflex/vocabulary_screen.dart';
import 'package:mocktail/mocktail.dart';

class FakeSidecar extends Mock implements SidecarClient {}

Map<String, dynamic> entry(
  int id,
  String term, {
  String status = 'learning',
}) => {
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
  'status': status,
  'media_id': 'm1',
  'media_title': 'Heat',
  'media_path': '/films/heat.mkv',
  'file_exists': false, // keeps the clip player (native libmpv) out of the test
  'start_ms': 1000,
  'end_ms': 3000,
  'offset_ms': 0,
  'due_at': null,
  'created_at': 1791900000,
};

void main() {
  late FakeSidecar sidecar;
  late Profiles profiles;
  final paths = <String>[];

  setUp(() async {
    sidecar = FakeSidecar();
    paths.clear();
    when(() => sidecar.send(any(), any(), any())).thenAnswer((i) async {
      final method = i.positionalArguments[0] as String;
      final path = i.positionalArguments[1] as String;
      paths.add('$method $path');
      if (path == '/profiles') {
        return {
          'profiles': [
            {
              'id': 1,
              'name': 'Me',
              'native_lang': 'ar',
              'target_lang': 'en',
              'level': 'B1',
            },
          ],
          'active_id': 1,
        };
      }
      if (path.startsWith('/vocabulary/films')) {
        return {
          'films': [
            {'media_id': 'm1', 'title': 'Heat', 'count': 2},
          ],
        };
      }
      if (path.startsWith('/review/due')) {
        return {
          'due_count': 2,
          'entries': [entry(1, 'reckless'), entry(2, 'bail')],
        };
      }
      if (path.startsWith('/review/1/preview')) {
        return {'again': 600, 'hard': 86400, 'good': 259200, 'easy': 777600};
      }
      if (path.startsWith('/vocabulary?')) {
        return {
          'total': 2,
          'entries': [entry(1, 'reckless'), entry(2, 'bail')],
        };
      }
      return <String, dynamic>{};
    });
    profiles = Profiles(sidecar);
    await profiles.load();
  });

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view
      ..physicalSize = const Size(1400, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: screen));
    await tester.pumpAndSettle();
  }

  testWidgets('search and status filters reach the sidecar', (tester) async {
    await pump(tester, VocabularyScreen(sidecar: sidecar, profiles: profiles));
    expect(find.text('reckless'), findsOneWidget);
    expect(find.text('Review 2 due'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'boss');
    await tester.pump(const Duration(milliseconds: 300));
    expect(paths.last, contains('q=boss'));

    await tester.tap(find.text('Known'));
    await tester.pumpAndSettle();
    expect(paths.last, allOf(contains('status=known'), contains('q=boss')));
  });

  testWidgets('a missing file disables Play clip', (tester) async {
    await pump(tester, VocabularyScreen(sidecar: sidecar, profiles: profiles));
    expect(find.text('File missing'), findsNWidgets(2));
  });

  testWidgets('delete then undo never deletes', (tester) async {
    await pump(tester, VocabularyScreen(sidecar: sidecar, profiles: profiles));
    await tester.tap(find.byTooltip('Delete').first);
    await tester.pump(); // starts the snackbar's slide-in
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('reckless'), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('reckless'), findsOneWidget);
    expect(paths.where((p) => p.startsWith('DELETE')), isEmpty);
  });

  testWidgets('delete without undo deletes after the snackbar', (tester) async {
    await pump(tester, VocabularyScreen(sidecar: sidecar, profiles: profiles));
    await tester.tap(find.byTooltip('Delete').first);
    await tester.pump(); // starts the snackbar's slide-in
    await tester.pump(const Duration(seconds: 1)); // in; its 5 s start now
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(paths, contains('DELETE /vocabulary/1'));
  });

  testWidgets('review: Space shows the answer, 3 grades Good', (tester) async {
    await pump(tester, ReviewScreen(sidecar: sidecar, nativeRtl: true));
    expect(find.text('Review  ·  1 of 2'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(find.text('3 days'), findsOneWidget); // the Good button's interval
    await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
    await tester.pumpAndSettle();
    verify(() => sidecar.send('POST', '/review/1', {'rating': 'good'}))
        .called(1);
    expect(find.text('Review  ·  2 of 2'), findsOneWidget);
  });

  test('intervals read like a person would say them', () {
    expect(interval(20), '<1 min');
    expect(interval(600), '10 min');
    expect(interval(7200), '2 h');
    expect(interval(86400), '1 day');
    expect(interval(259200), '3 days');
    expect(interval(86400 * 90), '3 mo');
  });

  test(
    'word lists: pasted text splits on commas, files keep the first column',
    () {
      expect(wordsFrom('go, house\n\n  cat \nrun,'), [
        'go',
        'house',
        'cat',
        'run',
      ]);
      expect(
        wordsFrom('word,count\ngo,120\nhouse;7\ncat\t3', firstColumn: true),
        ['word', 'go', 'house', 'cat'],
      );
    },
  );
}
