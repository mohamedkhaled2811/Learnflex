import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/player/domain/entities/media_session.dart';
import 'package:learnflex/features/player/domain/entities/playback_snapshot.dart';
import 'package:learnflex/features/player/domain/entities/player_preferences.dart';
import 'package:learnflex/features/player/domain/repositories/media_repository.dart';
import 'package:learnflex/features/player/domain/repositories/player_preferences_repository.dart';
import 'package:learnflex/features/player/domain/usecases/replay_line.dart';
import 'package:learnflex/features/player/domain/usecases/save_position.dart';
import 'package:learnflex/features/player/domain/usecases/seek_by.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_cubit.dart';
import 'package:learnflex/features/player/presentation/widgets/resume_prompt.dart';
import 'package:learnflex/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../support/fake_video_player.dart';

class FakeMedia extends Mock implements MediaRepository {}

class FakePreferences extends Mock implements PlayerPreferencesRepository {}

const halfway = Duration(minutes: 20);
const hour = Duration(hours: 1);

void main() {
  late FakeVideoPlayer player;
  late FakeMedia media;
  late FakePreferences preferences;
  late PlaybackCubit cubit;

  setUpAll(() {
    registerFallbackValue(Duration.zero);
    registerFallbackValue(false);
    registerFallbackValue('');
  });

  setUp(() {
    player = FakeVideoPlayer()
      ..snapshot = const PlaybackSnapshot(duration: hour);
    media = FakeMedia();
    preferences = FakePreferences();
    when(() => media.open(any())).thenAnswer(
      (_) async =>
          const Right(MediaSession(mediaId: 'm1', savedPosition: halfway)),
    );
    when(
      () => media.savePosition(
        any(),
        position: any(named: 'position'),
        finished: any(named: 'finished'),
      ),
    ).thenAnswer((_) async => const Right(unit));
    when(() => preferences.load())
        .thenAnswer((_) async => const Right(PlayerPreferences()));
    when(
      () => preferences.save(
        pauseOnUnknown: any(named: 'pauseOnUnknown'),
        whisperModel: any(named: 'whisperModel'),
      ),
    ).thenAnswer((_) async => const Right(unit));
    cubit = PlaybackCubit(
      player,
      media,
      preferences,
      SavePosition(media),
      SeekBy(player),
      ReplayLine(player),
      every: const Duration(hours: 1),
    );
  });

  tearDown(() async {
    if (!cubit.isClosed) unawaited(cubit.close());
    await player.close();
  });

  /// Opens a resumable file and pumps the prompt wired as the player wires it.
  Future<void> pumpPrompt(WidgetTester tester) async {
    await tester.runAsync(
      () => cubit.open((path: '/films/one.mkv', resume: null, prewatch: true)),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: ResumePrompt(
              at: halfway,
              onAnswer: (resume) => unawaited(cubit.answerResume(resume)),
              onDismiss: cubit.dismissResumeOffer,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  void neverSaved() => verifyNever(
    () => media.savePosition(
      any(),
      position: any(named: 'position'),
      finished: any(named: 'finished'),
    ),
  );

  testWidgets('Start over clears the saved spot at once', (tester) async {
    await pumpPrompt(tester);

    await tester.tap(find.text('Start over'));
    await tester.pump();
    await tester.pump();

    expect(cubit.state.resumeOffer, isNull);
    verify(
      () => media.savePosition('m1', position: Duration.zero, finished: false),
    ).called(1);
  });

  testWidgets('the close button dismisses the offer and saves nothing', (
    tester,
  ) async {
    await pumpPrompt(tester);

    await tester.tap(find.byTooltip('Dismiss resume offer'));
    await tester.pump();

    expect(cubit.state.resumeOffer, isNull);
    neverSaved();

    // Leaving the player afterwards still keeps the offered spot.
    await tester.runAsync(() => cubit.pauseAndSave());
    neverSaved();
  });

  testWidgets('Resume goes on from the offered spot and saves it', (
    tester,
  ) async {
    await pumpPrompt(tester);

    await tester.tap(find.text('Resume'));
    await tester.pump();
    await tester.pump();

    expect(player.seeks, [halfway]);
    expect(cubit.state.resumeOffer, isNull);
    verify(() => media.savePosition('m1', position: halfway, finished: false))
        .called(1);
  });
}
