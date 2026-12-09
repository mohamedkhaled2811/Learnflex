import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/design/lab/design_lab.dart';
import 'package:learnflex/core/design/lab/lab_palettes.dart';
import 'package:learnflex/core/di/injection.dart';
import 'package:learnflex/core/routing/routes.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/profiles/data/profiles_api_repository.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/review/data/review_api_repository.dart';
import 'package:learnflex/features/review/presentation/cubit/review_cubit.dart';
import 'package:learnflex/features/review/presentation/review_screen.dart';
import 'package:learnflex/features/vocabulary/data/vocabulary_api_repository.dart';
import 'package:learnflex/features/vocabulary/presentation/cubit/vocabulary_cubit.dart';
import 'package:learnflex/features/vocabulary/presentation/vocabulary_screen.dart';
import 'package:learnflex/l10n/app_localizations.dart';
import 'package:learnflex/routes_manager.dart';
import 'package:mocktail/mocktail.dart';

class FakeSidecar extends Mock implements SidecarClient {}

Map<String, dynamic> entry(int id, String term) => {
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
  'media_id': 'm1',
  'media_title': 'Heat',
  'media_path': '/films/heat.mkv',
  'file_exists': false,
  'start_ms': 1000,
  'end_ms': 3000,
  'offset_ms': 0,
  'due_at': null,
  'created_at': 1791900000,
};

void main() {
  late FakeSidecar sidecar;

  setUp(() {
    sidecar = FakeSidecar();
    when(() => sidecar.send(any(), any(), any())).thenAnswer((i) async {
      final path = i.positionalArguments[1] as String;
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
      if (path.startsWith('/vocabulary/films') ||
          path.startsWith('/review/due')) {
        return {
          'due_count': 1,
          'films': [
            {
              'media_id': 'm1',
              'title': 'Heat',
              'count': 1,
              'learning': 1,
              'due': 1,
            },
          ],
          'entries': [entry(1, 'reckless')],
        };
      }
      if (path.startsWith('/vocabulary?')) {
        return {
          'total': 1,
          'entries': [entry(1, 'reckless')],
        };
      }
      return <String, dynamic>{};
    });
    // The real app registers these; the generator builds one per visit.
    sl.registerFactory(
      () => VocabularyCubit(
        VocabularyApiRepository(sidecar),
        ReviewApiRepository(sidecar),
      ),
    );
    sl.registerFactory(() => ReviewCubit(ReviewApiRepository(sidecar)));
  });

  tearDown(resetDependencies);

  /// The app's own shape: the profiles above MaterialApp, the routes on it.
  Future<void> pumpApp(
    WidgetTester tester,
    void Function(BuildContext) open,
  ) async {
    tester.view
      ..physicalSize = const Size(1400, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => ProfilesCubit(ProfilesApiRepository(sidecar))..load(),
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          onGenerateRoute: RouteGenerator.onGenerateRoute,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => open(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('the vocabulary route builds the screen with a loaded cubit', (
    tester,
  ) async {
    await pumpApp(
      tester,
      (context) => Navigator.of(context).pushNamed(Routes.vocabulary),
    );

    expect(find.byType(VocabularyScreen), findsOneWidget);
    expect(find.text('reckless'), findsOneWidget);
  });

  testWidgets('the vocabulary route repaints when the lab reseats the accent', (
    tester,
  ) async {
    addTearDown(DesignLab.reset);
    await pumpApp(
      tester,
      (context) => Navigator.of(context).pushNamed(Routes.vocabulary),
    );
    bool showing(Color color) => tester
        .widgetList<Container>(find.byType(Container))
        .any(
          (w) =>
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).color == color,
        );
    expect(showing(LabThemes.violet.accent), isTrue);

    DesignLab.selectTheme(LabThemes.emerald);
    await tester.pump();
    await tester.pump();

    expect(showing(LabThemes.emerald.accent), isTrue);
    expect(showing(LabThemes.violet.accent), isFalse);
  });

  testWidgets('the review route carries the reading direction it was given', (
    tester,
  ) async {
    await pumpApp(
      tester,
      (context) => Navigator.of(context)
          .pushNamed(Routes.review, arguments: (film: null, nativeRtl: true)),
    );

    expect(find.byType(ReviewScreen), findsOneWidget);
    expect(
      tester.widget<ReviewScreen>(find.byType(ReviewScreen)).nativeRtl,
      isTrue,
    );
  });

  testWidgets('the review route given a film reviews that film', (
    tester,
  ) async {
    await pumpApp(
      tester,
      (context) => Navigator.of(context)
          .pushNamed(Routes.review, arguments: (film: 'm1', nativeRtl: false)),
    );

    verify(
      () => sidecar.send(
        'GET',
        '/review/media/m1?limit=${ReviewCubit.filmPageSize}',
      ),
    ).called(1);
  });

  test('a name no screen answers to is refused', () {
    expect(
      () =>
          RouteGenerator.onGenerateRoute(const RouteSettings(name: '/nowhere')),
      throwsFlutterError,
    );
  });
}
