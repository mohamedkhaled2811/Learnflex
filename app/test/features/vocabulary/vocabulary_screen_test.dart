import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/profiles/data/profiles_api_repository.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/review/data/review_api_repository.dart';
import 'package:learnflex/features/vocabulary/data/vocabulary_api_repository.dart';
import 'package:learnflex/features/vocabulary/presentation/cubit/vocabulary_cubit.dart';
import 'package:learnflex/features/vocabulary/presentation/vocabulary_screen.dart';
import 'package:learnflex/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class FakeSidecar extends Mock implements SidecarClient {}

Map<String, dynamic> entry(int id, String term, {String status = 'learning'}) =>
    {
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
  final paths = <String>[];

  setUp(() {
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
            {
              'media_id': 'm1',
              'title': 'Heat',
              'count': 2,
              'learning': 2,
              'due': 1,
            },
          ],
        };
      }
      if (path.startsWith('/review/due')) {
        return {
          'due_count': 2,
          'entries': [entry(1, 'reckless'), entry(2, 'bail')],
        };
      }
      if (path.startsWith('/vocabulary?')) {
        return {
          'total': 2,
          'entries': [entry(1, 'reckless'), entry(2, 'bail')],
        };
      }
      return <String, dynamic>{};
    });
  });

  /// The screen with its cubits: the profiles for the learner's language, and
  /// the vocabulary list with its review count.
  Future<void> pump(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1400, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) =>
                ProfilesCubit(ProfilesApiRepository(sidecar))..load(),
          ),
          BlocProvider(
            create: (_) => VocabularyCubit(
              VocabularyApiRepository(sidecar),
              ReviewApiRepository(sidecar),
            )..load(),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const VocabularyScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the screen title is a semantics heading', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);

    expect(
      isSemanticsHeader(tester, find.text('Vocabulary · 2 words')),
      isTrue,
    );
    semantics.dispose();
  });

  testWidgets('search and status filters reach the sidecar', (tester) async {
    await pump(tester);
    expect(find.text('reckless'), findsOneWidget);
    expect(find.text('Review 2 due'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'boss');
    await tester.pump(const Duration(milliseconds: 300));
    expect(paths.last, contains('q=boss'));

    await tester.tap(find.text('Known'));
    await tester.pumpAndSettle();
    expect(paths.last, allOf(contains('status=known'), contains('q=boss')));
  });

  testWidgets('a film filter can be set back to any', (tester) async {
    await pump(tester);

    await tester.tap(find.text('Video: any'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Heat').last);
    await tester.pumpAndSettle();
    expect(paths.last, contains('media_id=m1'));

    await tester.tap(find.text('Video: Heat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('any').last);
    await tester.pumpAndSettle();
    expect(paths.last, isNot(contains('media_id')));
    expect(find.text('Video: any'), findsOneWidget);
  });

  testWidgets('a missing file disables Play clip', (tester) async {
    await pump(tester);
    expect(find.text('File missing'), findsNWidgets(2));
  });

  testWidgets('the note action is labelled Add note', (tester) async {
    await pump(tester);
    expect(find.text('Add note'), findsNWidgets(2));
    expect(find.text('Note'), findsNothing);
  });

  testWidgets('delete then undo never deletes', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Delete').first);
    await tester.pump(); // the snackbar slides in
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('reckless'), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('reckless'), findsOneWidget);
    expect(paths.where((p) => p.startsWith('DELETE')), isEmpty);
  });

  testWidgets('delete without undo deletes after the snackbar', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Delete').first);
    await tester.pump(); // the snackbar slides in
    await tester.pump(
      const Duration(seconds: 1),
    ); // it is up, and starts its 5 s
    await tester.pump(
      const Duration(seconds: 6),
    ); // its 5 s are over: delete runs
    await tester.pumpAndSettle();
    expect(paths, contains('DELETE /vocabulary/1'));
  });
}
