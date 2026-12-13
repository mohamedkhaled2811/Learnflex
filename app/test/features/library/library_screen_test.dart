import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/library/data/library_api_repository.dart';
import 'package:learnflex/features/library/presentation/cubit/library_cubit.dart';
import 'package:learnflex/features/library/presentation/library_screen.dart';
import 'package:learnflex/features/library/presentation/widgets/folder_card.dart';
import 'package:learnflex/features/library/presentation/widgets/library_hero.dart';
import 'package:learnflex/features/library/presentation/widgets/video_card.dart';
import 'package:learnflex/features/profiles/data/profiles_api_repository.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/settings/domain/repositories/media_folder_repository.dart';
import 'package:learnflex/features/settings/domain/usecases/add_media_folder.dart';
import 'package:learnflex/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import '../../support/settings_wire.dart';

class FakeSidecar extends Mock implements SidecarClient {}

class FakeFolders extends Mock implements MediaFolderRepository {}

Map<String, dynamic> video(
  int n, {
  String status = 'new',
  int position = 0,
  bool subs = true,
}) => {
  'path': '/v/Show/S01E0$n.mkv',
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

final library = {
  'folders': [
    {'path': '/v/Show', 'name': 'Show', 'count': 4},
  ],
  'videos': [
    video(1, status: 'watched'),
    video(2, status: 'progress', position: 1834000),
    video(3),
    video(4, subs: false),
  ],
  'resume': {
    'path': '/v/Show/S01E02.mkv',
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

/// Whether the widget [finder] finds is flagged as a semantics heading.
bool isSemanticsHeader(WidgetTester tester, Finder finder) =>
    tester.getSemantics(finder).getSemanticsData().flagsCollection.isHeader;

void main() {
  late FakeSidecar sidecar;
  late FakeFolders folders;
  final paths = <String>[];

  setUp(() {
    sidecar = FakeSidecar();
    folders = FakeFolders();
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
      if (path == '/library') return library;
      return <String, dynamic>{};
    });
  });

  Future<void> pump(
    WidgetTester tester,
    Size size, {
    Map<String, dynamic>? wire,
  }) async {
    if (wire != null) {
      when(() => sidecar.send('GET', '/library')).thenAnswer((_) async => wire);
    }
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
            create: (_) => LibraryCubit(
              LibraryApiRepository(sidecar),
              AddMediaFolder(folders),
            ),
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

  testWidgets('the library opens with every video and the one to resume', (
    tester,
  ) async {
    await pump(tester, const Size(1440, 1400));
    expect(paths, contains('/library'));
    // The hero titles the resumed file's name, with no breadcrumb above it.
    expect(
      find.descendant(
        of: find.byType(LibraryHero),
        matching: find.text('S01E02'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(LibraryHero),
        matching: find.text('Show'),
      ),
      findsNothing,
    );
    expect(find.text('S01E02'), findsWidgets);
    expect(find.text('30:34 of 44:10 · 14 min left'), findsOneWidget);
    expect(find.text('Coming up when you resume'), findsWidgets);
    expect(find.text('scrape by'), findsOneWidget);
    expect(find.text('Episodes'), findsOneWidget);
    expect(find.text('4 videos · 1 folder'), findsOneWidget);
  });

  testWidgets('the duration sits inside the grid frame, bottom-right, not '
      'under its title', (tester) async {
    await pump(tester, const Size(1440, 1400));

    final duration = find.text('44:10').first;
    expect(find.text('44:10'), findsWidgets);
    expect(
      find.ancestor(of: duration, matching: find.byType(CardTitle)),
      findsNothing,
    );
    expect(
      find.ancestor(of: duration, matching: find.byType(DurationBadge)),
      findsOneWidget,
    );
    final frame = tester.getRect(find.byType(FrameStill).first);
    final badge = tester.getRect(duration);
    expect(badge.bottom, lessThanOrEqualTo(frame.bottom));
    expect(badge.right, lessThanOrEqualTo(frame.right));
    expect(tester.getCenter(duration).dx, greaterThan(frame.center.dx));
    expect(tester.getCenter(duration).dy, greaterThan(frame.center.dy));
    expect(
      find.descendant(
        of: find.byType(VideoCard).first,
        matching: find.byIcon(AppIcons.play),
      ),
      findsNothing,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is MouseRegion && w.cursor == SystemMouseCursors.click,
      ),
      findsWidgets,
    );
  });

  testWidgets('the grid narrows to the videos the filter names', (
    tester,
  ) async {
    await pump(tester, const Size(1440, 1400));

    await tester.tap(find.text('Unwatched'));
    await tester.pumpAndSettle();
    expect(find.text('S01E01'), findsNothing);
    expect(find.text('S01E03'), findsOneWidget);
  });

  testWidgets('the search finds a video by its name', (tester) async {
    await pump(tester, const Size(1440, 1400));

    await tester.tap(find.byTooltip('Search the library'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'E03');
    await tester.pumpAndSettle();

    expect(find.text('S01E03'), findsOneWidget);
    expect(find.text('S01E01'), findsNothing);
  });

  testWidgets('the refresh reads the folders again', (tester) async {
    await pump(tester, const Size(1440, 1400));
    final reads = paths.where((p) => p == '/library').length;

    await tester.tap(find.byTooltip('Refresh the library'));
    await tester.pumpAndSettle();

    expect(paths.where((p) => p == '/library').length, reads + 1);
  });

  testWidgets('no folders yet asks for the first one', (tester) async {
    await pump(
      tester,
      const Size(1440, 1400),
      wire: {'folders': <Object>[], 'videos': <Object>[], 'resume': null},
    );

    expect(find.text('Add a folder of videos'), findsOneWidget);
    expect(find.text('Episodes'), findsNothing);
  });

  testWidgets('the settings stay reachable when the provider did not load', (
    tester,
  ) async {
    when(() => sidecar.send('GET', '/settings'))
        .thenThrow(Exception('sidecar down'));
    await pump(tester, const Size(1440, 1400));

    expect(find.byTooltip('Settings'), findsOneWidget);
  });

  group('folders', () {
    Map<String, dynamic> file(String path, {String status = 'new'}) => {
      'path': path,
      'file': path.split('/').last,
      'title': path.split('/').last.split('.').first,
      'duration_ms': 2650000,
      'position_ms': 0,
      'status': status,
      'subtitles': ['EN'],
      'has_subtitles': true,
      'saved_words': 0,
    };
    final nested = {
      'folders': [
        {'path': '/v', 'name': 'v', 'count': 5},
      ],
      'videos': [
        file('/v/Dark/Season 1/one.mkv', status: 'watched'),
        file('/v/Dark/Season 1/two.mkv'),
        file('/v/Dark/Season 1/three.mkv'),
        file('/v/Heat/heat.mkv'),
        file('/v/loose.mkv'),
      ],
      'resume': null,
    };

    testWidgets('a folder of many videos is one card, a folder of one is its '
        'video', (tester) async {
      await pump(tester, const Size(1440, 1400), wire: nested);

      expect(find.text('Dark'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(FolderCard),
          matching: find.byType(VideoCard),
        ),
        findsNWidgets(3),
        reason: 'a folder that fits its row draws its videos like cards',
      );
      expect(find.text('heat'), findsOneWidget);
      expect(find.text('loose'), findsOneWidget);
      expect(find.text('one'), findsOneWidget);
      expect(find.text('three'), findsOneWidget);
    });

    testWidgets('a folder with more videos than its row fits marks the rest', (
      tester,
    ) async {
      await pump(
        tester,
        const Size(1440, 1400),
        wire: {
          'folders': [
            {'path': '/v', 'name': 'v', 'count': 10},
          ],
          'videos': [for (var i = 1; i <= 10; i++) file('/v/Show/v$i.mkv')],
          'resume': null,
        },
      );

      expect(find.text('More videos'), findsOneWidget);
      expect(find.text('+6'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(FolderCard),
          matching: find.byType(VideoCard),
        ),
        findsNothing,
        reason: 'a full row titles its videos under their stills',
      );

      await tester.tap(find.text('More videos'));
      await tester.pumpAndSettle();
      expect(find.text('v10'), findsOneWidget);
      expect(find.text('10 videos'), findsOneWidget);
    });

    testWidgets('adjacent episodes with long shared prefixes read apart', (
      tester,
    ) async {
      Map<String, dynamic> titled(String path, String title) => {
        'path': path,
        'file': path.split('/').last,
        'title': title,
        'duration_ms': 2650000,
        'position_ms': 0,
        'status': 'new',
        'subtitles': ['EN'],
        'has_subtitles': true,
        'saved_words': 0,
      };
      const firstDotted =
          'The.Great.Show.S01E01.The.Beginning.of.the.Journey.2160p.WEB-DL.DDP5.1.H.265-GROUP';
      await pump(
        tester,
        const Size(1440, 1400),
        wire: {
          'folders': [
            {'path': '/v', 'name': 'v', 'count': 3},
          ],
          'videos': [
            titled('/v/first.mkv', firstDotted),
            titled(
              '/v/second.mkv',
              'The.Great.Show.S01E02.The.Journey.Continues.Onward.2160p.WEB-DL.DDP5.1.H.265-GROUP',
            ),
            titled(
              '/v/third.mkv',
              'The Great Show 2025 S05E03 Chapter Three 1080p NF WEB-DL DDP5.1 H.264-GROUP',
            ),
          ],
          'resume': null,
        },
      );

      expect(
        find.text('The.Great.Show.S01E01.The.Beginning.of.the.Journey'),
        findsOneWidget,
      );
      expect(
        find.text('The.Great.Show.S01E02.The.Journey.Continues.Onward'),
        findsOneWidget,
      );
      expect(
        find.text('The Great Show 2025 S05E03 Chapter Three'),
        findsOneWidget,
      );
      expect(find.text('2160p WEB-DL DDP5.1 H.265-GROUP'), findsNWidgets(2));
      expect(find.text('1080p NF WEB-DL DDP5.1 H.264-GROUP'), findsOneWidget);
      expect(
        find.byWidgetPredicate((w) => w is Tooltip && w.message == firstDotted),
        findsOneWidget,
      );
    });

    testWidgets('a folder chip duration sits inside its frame, '
        'bottom-right, not under its title', (tester) async {
      await pump(
        tester,
        const Size(1440, 1400),
        wire: {
          'folders': [
            {'path': '/v', 'name': 'v', 'count': 10},
          ],
          'videos': [for (var i = 1; i <= 10; i++) file('/v/Show/v$i.mkv')],
          'resume': null,
        },
      );

      final duration = find.text('44:10').first;
      expect(find.text('44:10'), findsWidgets);
      expect(
        find.ancestor(of: duration, matching: find.byType(CardTitle)),
        findsNothing,
      );
      expect(
        find.ancestor(of: duration, matching: find.byType(DurationBadge)),
        findsOneWidget,
      );
      final frame = tester.getRect(find.byType(FrameStill).first);
      final badge = tester.getRect(duration);
      expect(badge.bottom, lessThanOrEqualTo(frame.bottom));
      expect(badge.right, lessThanOrEqualTo(frame.right));
      expect(tester.getCenter(duration).dx, greaterThan(frame.center.dx));
      expect(tester.getCenter(duration).dy, greaterThan(frame.center.dy));
      expect(
        find.descendant(
          of: find.byType(FolderCard).first,
          matching: find.byIcon(AppIcons.play),
        ),
        findsNothing,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is MouseRegion && w.cursor == SystemMouseCursors.click,
        ),
        findsWidgets,
      );
    });

    testWidgets('opening a folder shows its videos, and the trail leads back', (
      tester,
    ) async {
      await pump(tester, const Size(1440, 1400), wire: nested);

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(find.text('one'), findsOneWidget);
      expect(find.text('Season 1'), findsOneWidget);
      expect(find.text('heat'), findsNothing);
      expect(find.text('3 videos'), findsWidgets);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('heat'), findsOneWidget);
      expect(find.text('Season 1'), findsNothing);
      expect(find.text('one'), findsOneWidget);
    });

    testWidgets('a folder card and its trail are semantics headings', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, const Size(1440, 1400), wire: nested);

      expect(
        isSemanticsHeader(
          tester,
          find.bySemanticsLabel(RegExp('Folder Dark, 3 videos')),
        ),
        isTrue,
      );

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(isSemanticsHeader(tester, find.text('Season 1')), isTrue);
      semantics.dispose();
    });

    testWidgets('the filter keeps a folder while any of its videos match', (
      tester,
    ) async {
      await pump(tester, const Size(1440, 1400), wire: nested);

      await tester.tap(find.text('In progress'));
      await tester.pumpAndSettle();
      expect(find.text('Dark'), findsNothing);
      await tester.tap(find.text('Unwatched'));
      await tester.pumpAndSettle();
      expect(find.text('Dark'), findsOneWidget);
    });

    testWidgets('the search finds a video inside a folder', (tester) async {
      await pump(tester, const Size(1440, 1400), wire: nested);

      await tester.tap(find.byTooltip('Search the library'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'thr');
      await tester.pumpAndSettle();

      expect(find.text('three'), findsOneWidget);
      expect(find.text('Dark'), findsNothing);
    });
  });

  testWidgets('section titles are semantics headings', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, const Size(1440, 1400));

    expect(isSemanticsHeader(tester, find.text('Episodes')), isTrue);
    expect(isSemanticsHeader(tester, find.text('4 videos · 1 folder')), isTrue);
    semantics.dispose();
  });

  testWidgets('it lays out at phone width', (tester) async {
    await pump(tester, const Size(390, 2400));
    expect(tester.takeException(), isNull);
    expect(find.text('Resume'), findsOneWidget);
  });
}
