import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/library/data/library_api_repository.dart';
import 'package:learnflex/features/library/presentation/cubit/library_cubit.dart';
import 'package:learnflex/features/library/presentation/library_screen.dart';
import 'package:learnflex/features/profiles/data/profiles_api_repository.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import '../../support/settings_wire.dart';

class FakeSidecar extends Mock implements SidecarClient {}

Map<String, dynamic> video(
  int n, {
  String status = 'new',
  int position = 0,
  bool subs = true,
}) => {
  'path': '/v/Show/Season 1/S01E0$n.mkv',
  'file': 'S01E0$n.mkv',
  'title': 'S01E0$n',
  'episode': n,
  'duration_ms': 2650000,
  'position_ms': position,
  'status': status,
  'subtitles': subs ? ['EN', 'AR'] : <String>[],
  'has_subtitles': subs,
  'known_pct': subs ? 86 : null,
  'new_words': subs ? 34 : null,
  'saved_words': 9,
};

final season = {
  'path': '/v/Show/Season 1',
  'name': 'Season 1',
  'parent': {'path': '/v/Show', 'name': 'Show'},
  'siblings': [
    {'path': '/v/Show/Season 1', 'name': 'Season 1', 'count': 4},
    {'path': '/v/Show/Season 2', 'name': 'Season 2', 'count': 6},
  ],
  'children': <Object>[],
  'videos': [
    video(1, status: 'watched'),
    video(2, status: 'progress', position: 1834000),
    video(3),
    video(4, subs: false),
  ],
  'resume': {
    'path': '/v/Show/Season 1/S01E02.mkv',
    'upcoming': {
      'minutes': 6,
      'count': 3,
      'words': [
        {
          'term': 'scrape by',
          'translation': 'بالكاد يعيش',
          'type': 'phrasal_verb',
          'at_ms': 1862000,
        },
        {
          'term': 'knack',
          'translation': 'موهبة',
          'type': 'word',
          'at_ms': 2020000,
        },
      ],
    },
  },
};

void main() {
  late FakeSidecar sidecar;
  final paths = <String>[];

  setUp(() {
    sidecar = FakeSidecar();
    paths.clear();
    when(() => sidecar.send(any(), any(), any())).thenAnswer((i) async {
      final path = i.positionalArguments[1] as String;
      paths.add(path);
      if (path == '/profiles') {
        return {
          'profiles': [
            {
              'id': 1,
              'name': 'Mohamed',
              'native_lang': 'ar',
              'target_lang': 'en',
              'level': 'B1',
            },
          ],
          'active_id': 1,
        };
      }
      if (path == '/settings') return settingsWire();
      if (path.startsWith('/library')) return season;
      return <String, dynamic>{};
    });
  });

  Future<void> pump(WidgetTester tester, Size size) async {
    tester.view
      ..physicalSize = size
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
            create: (_) => LibraryCubit(LibraryApiRepository(sidecar)),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const LibraryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the folder shown last opens with its video to resume', (
    tester,
  ) async {
    await pump(tester, const Size(1440, 1400));
    expect(paths, contains('/library')); // no path: the folder shown last
    expect(find.text('Show'), findsWidgets);
    expect(find.text('Season 1 · Episode 2'), findsOneWidget);
    expect(find.text('30:34 of 44:10 · 14 min left'), findsOneWidget);
    expect(find.text('Coming up when you resume'), findsWidgets);
    expect(find.text('scrape by'), findsOneWidget);
    expect(find.text('Ollama · local'), findsOneWidget);
    expect(find.text('No subtitle file'), findsOneWidget);
    expect(find.text('9 words saved'), findsOneWidget);
    expect(find.text('Episodes'), findsOneWidget);

    await tester.tap(find.text('Unwatched'));
    await tester.pumpAndSettle();
    expect(find.text('Episode 1'), findsNothing);
    expect(find.text('Episode 3'), findsOneWidget);

    await tester.tap(find.text('Season 1').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Season 2'));
    await tester.pumpAndSettle();
    expect(paths.last, '/library?path=%2Fv%2FShow%2FSeason+2');
  });

  testWidgets('it lays out at phone width', (tester) async {
    await pump(tester, const Size(390, 2400));
    expect(tester.takeException(), isNull);
    expect(find.text('Resume'), findsOneWidget);
  });
}
