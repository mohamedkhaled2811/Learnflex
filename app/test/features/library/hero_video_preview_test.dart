import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/routing/routes.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/library/data/library_api_repository.dart';
import 'package:learnflex/features/library/presentation/cubit/library_cubit.dart';
import 'package:learnflex/features/library/presentation/library_screen.dart';
import 'package:learnflex/features/library/presentation/widgets/hero_video_preview.dart';
import 'package:learnflex/features/profiles/data/profiles_api_repository.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/review/data/review_api_repository.dart';
import 'package:learnflex/features/review/presentation/cubit/review_cubit.dart';
import 'package:learnflex/features/review/presentation/review_screen.dart';
import 'package:learnflex/features/settings/domain/repositories/media_folder_repository.dart';
import 'package:learnflex/features/settings/domain/usecases/add_media_folder.dart';
import 'package:learnflex/features/vocabulary/data/vocabulary_api_repository.dart';
import 'package:learnflex/features/vocabulary/presentation/cubit/vocabulary_cubit.dart';
import 'package:learnflex/features/vocabulary/presentation/vocabulary_screen.dart';
import 'package:learnflex/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import '../../support/settings_wire.dart';

/// A stand-in hero engine: records what the preview asked of it and lets the
/// test drive its streams.
class FakeHeroPreviewPlayback implements HeroPreviewPlayback {
  final _positions = StreamController<Duration>.broadcast();
  final _durations = StreamController<Duration>.broadcast();
  final _completions = StreamController<bool>.broadcast();
  final _failures = StreamController<Object>.broadcast();

  String? openedPath;
  Duration? openedStart;
  Duration? openedEnd;
  bool? openedPlaying;
  final playingCalls = <bool>[];
  final seeks = <Duration>[];
  bool disposed = false;

  @override
  Stream<Duration> get position => _positions.stream;

  @override
  Stream<Duration> get duration => _durations.stream;

  @override
  Stream<bool> get completed => _completions.stream;

  @override
  Stream<Object> get errors => _failures.stream;

  @override
  Future<void> open(
    String path, {
    required Duration startAt,
    Duration? endAt,
    required bool playing,
  }) async {
    openedPath = path;
    openedStart = startAt;
    openedEnd = endAt;
    openedPlaying = playing;
  }

  @override
  Future<void> setPlaying(bool playing) async => playingCalls.add(playing);

  @override
  Future<void> seek(Duration to) async => seeks.add(to);

  @override
  Widget video(BuildContext context) =>
      const SizedBox.expand(key: Key('fake-preview-video'));

  @override
  Future<void> dispose() async {
    disposed = true;
    await _positions.close();
    await _durations.close();
    await _completions.close();
    await _failures.close();
  }

  void emitPosition(Duration at) => _positions.add(at);

  void emitError() => _failures.add(StateError('cannot play'));
}

void main() {
  Future<FakeHeroPreviewPlayback> pumpPreview(
    WidgetTester tester, {
    Duration position = const Duration(seconds: 95),
    Duration? duration = const Duration(seconds: 600),
    bool playing = true,
  }) async {
    final fake = FakeHeroPreviewPlayback();
    tester.view
      ..physicalSize = const Size(1200, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 800,
          height: 450,
          child: HeroVideoPreview(
            path: '/v/film.mkv',
            position: position,
            duration: duration,
            playing: playing,
            createPlayback: () => fake,
          ),
        ),
      ),
    );
    await tester.pump();
    return fake;
  }

  testWidgets('opens a little before the saved position, for a short pass', (
    tester,
  ) async {
    final fake = await pumpPreview(tester);
    expect(fake.openedPath, '/v/film.mkv');
    expect(fake.openedStart, const Duration(seconds: 85));
    expect(fake.openedEnd, const Duration(seconds: 115));
    expect(fake.openedPlaying, isTrue);
    expect(find.byKey(const Key('fake-preview-video')), findsOneWidget);

    AnimatedOpacity opacity(WidgetTester t) =>
        t.widget(find.byType(AnimatedOpacity));
    expect(opacity(tester).opacity, 0);
    fake.emitPosition(const Duration(seconds: 86));
    await tester.pump();
    await tester.pump();
    expect(opacity(tester).opacity, 1);
  });

  testWidgets('a stop near the start previews from the file\'s start', (
    tester,
  ) async {
    final fake = await pumpPreview(
      tester,
      position: const Duration(seconds: 5),
    );
    expect(fake.openedStart, Duration.zero);
    expect(fake.openedEnd, const Duration(seconds: 30));
  });

  testWidgets('loops back to the start at the end of its pass', (tester) async {
    final fake = await pumpPreview(tester);
    fake.emitPosition(const Duration(seconds: 116));
    await tester.pump();
    expect(fake.seeks, [const Duration(seconds: 85)]);

    fake.emitPosition(const Duration(seconds: 117));
    await tester.pump();
    expect(fake.seeks, hasLength(1));

    fake.emitPosition(const Duration(seconds: 90));
    await tester.pump();
    fake.emitPosition(const Duration(seconds: 116));
    await tester.pump();
    expect(fake.seeks, hasLength(2));
  });

  testWidgets('holds when told not to play, and plays when told to', (
    tester,
  ) async {
    final fake = FakeHeroPreviewPlayback();
    tester.view
      ..physicalSize = const Size(1200, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget tree(bool playing) => MaterialApp(
      home: SizedBox(
        width: 800,
        height: 450,
        child: HeroVideoPreview(
          path: '/v/film.mkv',
          position: const Duration(seconds: 95),
          duration: const Duration(seconds: 600),
          playing: playing,
          createPlayback: () => fake,
        ),
      ),
    );
    await tester.pumpWidget(tree(false));
    await tester.pump();
    expect(fake.openedPlaying, isFalse);

    await tester.pumpWidget(tree(true));
    await tester.pump();
    expect(fake.playingCalls, [true]);
  });

  testWidgets('a file that cannot play falls back to nothing', (tester) async {
    final fake = await pumpPreview(tester);
    expect(find.byKey(const Key('fake-preview-video')), findsOneWidget);
    fake.emitError();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('fake-preview-video')), findsNothing);
  });

  testWidgets('the library previews the resumed video and tapping resumes', (
    tester,
  ) async {
    final sidecar = MockSidecar();
    final folders = MockFolders();
    final paths = <String>[];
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
      if (path == '/library') return _libraryWire;
      return <String, dynamic>{};
    });

    final fake = FakeHeroPreviewPlayback();
    RouteSettings? pushed;
    tester.view
      ..physicalSize = const Size(1600, 1000)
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
          home: LibraryScreen(createHeroPreview: () => fake),
          onGenerateRoute: (settings) {
            pushed = settings;
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => const SizedBox.shrink(),
            );
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // The resumed video, a little before the saved position at 30:34.
    expect(fake.openedPath, '/v/Show/S01E02.mkv');
    expect(fake.openedStart, const Duration(seconds: 1824));
    expect(fake.openedEnd, const Duration(seconds: 1854));
    expect(fake.openedPlaying, isTrue);

    // Tapping the empty hero over the picture resumes it in the player.
    await tester.tapAt(const Offset(800, 140));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(pushed?.name, Routes.player);
    final request = pushed!.arguments as PlayerRequest;
    expect(request.path, '/v/Show/S01E02.mkv');
    expect(request.resume, isTrue);
    expect(request.prewatch, isFalse);
    // The preview holds while the player covers the library.
    expect(fake.playingCalls, contains(false));

    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(fake.playingCalls.last, isTrue);
    expect(paths.where((p) => p == '/library').length, greaterThanOrEqualTo(2));

    // The resume button under the tap layer still takes its own tap.
    pushed = null;
    await tester.tap(find.text('Resume'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(pushed?.name, Routes.player);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await fake.dispose();
  });

  testWidgets('the segments switch tabs on the same page', (tester) async {
    final sidecar = MockSidecar();
    final folders = MockFolders();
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
      if (path == '/library') return _libraryWire;
      if (path.startsWith('/vocabulary?')) {
        return {
          'total': 1,
          'entries': [_entry],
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
          'entries': [_entry],
        };
      }
      return <String, dynamic>{};
    });

    final fake = FakeHeroPreviewPlayback();
    tester.view
      ..physicalSize = const Size(1600, 1000)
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
          home: LibraryScreen(
            createHeroPreview: () => fake,
            createVocabularyCubit: () => VocabularyCubit(
              VocabularyApiRepository(sidecar),
              ReviewApiRepository(sidecar),
            ),
            createReviewCubit: () => ReviewCubit(ReviewApiRepository(sidecar)),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(VocabularyScreen), findsNothing);
    expect(find.byType(ReviewScreen), findsNothing);

    await tester.tap(find.text('Vocabulary'));
    await tester.pumpAndSettle();
    expect(find.byType(VocabularyScreen), findsOneWidget);
    expect(find.text('reckless'), findsOneWidget);
    // The lab rides with the page, so its choices can be judged here too.
    expect(find.text('Design lab'), findsOneWidget);

    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    expect(find.byType(ReviewScreen), findsOneWidget);

    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(find.text('Episode 2'), findsWidgets);

    await fake.dispose();
  });
}

class MockSidecar extends Mock implements SidecarClient {}

class MockFolders extends Mock implements MediaFolderRepository {}

final _libraryWire = {
  'folders': [
    {'path': '/v/Show', 'name': 'Show', 'count': 2},
  ],
  'videos': [
    {
      'path': '/v/Show/S01E01.mkv',
      'file': 'S01E01.mkv',
      'title': 'S01E01',
      'episode': 1,
      'duration_ms': 2650000,
      'position_ms': 0,
      'status': 'watched',
      'subtitles': ['EN'],
      'has_subtitles': true,
      'known_pct': 86,
      'new_words': 34,
      'saved_words': 9,
    },
    {
      'path': '/v/Show/S01E02.mkv',
      'file': 'S01E02.mkv',
      'title': 'S01E02',
      'episode': 2,
      'duration_ms': 2650000,
      'position_ms': 1834000,
      'status': 'progress',
      'subtitles': ['EN', 'AR'],
      'has_subtitles': true,
      'known_pct': 86,
      'new_words': 34,
      'saved_words': 9,
    },
  ],
  'resume': {
    'path': '/v/Show/S01E02.mkv',
    'upcoming': {
      'minutes': 6,
      'count': 3,
      'words': [
        {
          'term': 'scrape by',
          'translation': 'x',
          'type': 'phrasal_verb',
          'at_ms': 1862000,
        },
      ],
    },
  },
};

final _entry = {
  'id': 1,
  'term': 'reckless',
  'lemma': 'reckless',
  'lang': 'en',
  'kind': 'word',
  'translation': 'x',
  'explanation': 'Doing something dangerous.',
  'ipa': null,
  'sentence': 'That was reckless, and you know it.',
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
