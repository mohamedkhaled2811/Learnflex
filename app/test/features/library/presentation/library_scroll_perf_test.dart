// The library at scale (#140): the grid builds only the rows near the
// viewport, a still decodes no wider than its frame draws it, and a folder
// far down the list still opens (and backs out of) by scrolling. Structural
// and behavioural asserts only — no timing thresholds.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/library/data/library_api_repository.dart';
import 'package:learnflex/features/library/presentation/cubit/library_cubit.dart';
import 'package:learnflex/features/library/presentation/library_screen.dart';
import 'package:learnflex/features/library/presentation/widgets/video_card.dart';
import 'package:learnflex/features/profiles/data/profiles_api_repository.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/settings/domain/repositories/media_folder_repository.dart';
import 'package:learnflex/features/settings/domain/usecases/add_media_folder.dart';
import 'package:learnflex/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/settings_wire.dart';

class FakeSidecar extends Mock implements SidecarClient {}

class FakeFolders extends Mock implements MediaFolderRepository {}

const _videoCount = 600;
const _folderCount = 40;
const _perFolder = _videoCount ~/ _folderCount;

/// A still every card can point at: the app icon, copied under one path.
const _still = 'assets/logo/app_icon.png';

void main() {
  late FakeSidecar sidecar;
  late FakeFolders folders;

  setUp(() {
    sidecar = FakeSidecar();
    folders = FakeFolders();
    when(() => sidecar.send(any(), any(), any())).thenAnswer((i) async {
      final path = i.positionalArguments[1] as String;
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
      return <String, dynamic>{};
    });
  });

  Map<String, dynamic> videoWire(String path, String title) => {
    'path': path,
    'file': path.split('/').last,
    'title': title,
    'duration_ms': 2650000,
    'position_ms': 0,
    'status': 'new',
    'subtitles': ['EN'],
    'has_subtitles': true,
    'saved_words': 0,
    'thumbnail': _still,
  };

  Map<String, dynamic> looseWire() => {
    'folders': [
      {'path': '/v', 'name': 'v', 'count': _videoCount},
    ],
    'videos': [
      for (var i = 0; i < _videoCount; i++)
        videoWire('/v/video$i.mkv', 'Perf Video $i'),
    ],
    'resume': null,
  };

  Map<String, dynamic> foldersWire() => {
    'folders': [
      {'path': '/v', 'name': 'v', 'count': _videoCount},
    ],
    'videos': [
      for (var f = 0; f < _folderCount; f++)
        for (var e = 0; e < _perFolder; e++)
          videoWire('/v/Show$f/Ep$e.mkv', 'Show$f Episode$e'),
    ],
    'resume': null,
  };

  Future<void> pump(
    WidgetTester tester,
    Size size,
    Map<String, dynamic> wire,
  ) async {
    when(() => sidecar.send('GET', '/library')).thenAnswer((_) async => wire);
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
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LibraryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Drags the library scroll view up until [finder] is on screen.
  Future<void> scrollUntilVisible(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -1200));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('only the rows near the viewport are built', (tester) async {
    await pump(tester, const Size(1440, 900), looseWire());

    final built = find.byType(VideoCard, skipOffstage: false).evaluate().length;
    expect(built, greaterThan(0));
    expect(built, lessThan(100));
    expect(find.text('Perf Video 599'), findsNothing);

    await scrollUntilVisible(tester, find.text('Perf Video 599'));
    expect(find.text('Perf Video 599'), findsOneWidget);
  });

  testWidgets('a still decodes no wider than the widest frame', (tester) async {
    await pump(tester, const Size(1440, 900), looseWire());

    final images = tester
        .widgetList<Image>(find.byType(Image, skipOffstage: false))
        .toList();
    expect(images, isNotEmpty);
    for (final image in images) {
      final provider = image.image;
      expect(
        provider,
        isA<ResizeImage>(),
        reason: 'every still carries a decode bound',
      );
      expect((provider as ResizeImage).width, lessThanOrEqualTo(AppScale.s640));
    }
  });

  testWidgets('a folder far down the list opens in view, and back returns', (
    tester,
  ) async {
    await pump(tester, const Size(1440, 900), foldersWire());

    await scrollUntilVisible(tester, find.text('Show39'));
    await tester.tap(find.text('Show39'));
    await tester.pumpAndSettle();
    expect(find.text('Show39 Episode0'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Show39'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('it lays out and scrolls at 800x600', (tester) async {
    await pump(tester, const Size(800, 600), looseWire());
    expect(tester.takeException(), isNull);

    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });
}
