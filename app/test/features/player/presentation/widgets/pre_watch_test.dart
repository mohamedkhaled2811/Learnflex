import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/player/domain/entities/player_track.dart';
import 'package:learnflex/features/player/presentation/widgets/pre_watch.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/loaded_cues.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_load_update.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/repositories/subtitle_repository.dart';
import 'package:learnflex/features/subtitles/domain/usecases/pick_default_source.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_cubit.dart';
import 'package:learnflex/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../support/fake_video_player.dart';

class FakeSubtitles extends Mock implements SubtitleRepository {}

class FakePicker extends Mock implements SubtitleFilePicker {}

const source = SubtitleSource(
  kind: SubtitleSourceKind.embedded,
  locator: '2',
  codec: 'subrip',
  lang: 'eng',
);

const otherSource = SubtitleSource(
  kind: SubtitleSourceKind.embedded,
  locator: '3',
  codec: 'subrip',
  lang: 'spa',
);

void main() {
  late FakeSubtitles repository;
  late SubtitlesCubit subtitles;
  late FakeVideoPlayer player;
  late StreamController<Result<SubtitleLoadUpdate>> pending;
  var retries = 0;
  final picks = <SubtitleSource>[];

  setUp(() {
    repository = FakeSubtitles();
    retries = 0;
    picks.clear();
    pending = StreamController<Result<SubtitleLoadUpdate>>();
    when(() => repository.watchCues(mediaId: 'film', source: source))
        .thenAnswer((_) {
          return pending.stream;
        });
    subtitles = SubtitlesCubit(
      repository,
      FakePicker(),
      const PickDefaultSource(),
    );
    player = FakeVideoPlayer();
  });

  tearDown(() async {
    await subtitles.close();
    await player.close();
    unawaited(pending.close());
  });

  Future<LoadedCues?> discover(List<SubtitleSource> sources) =>
      subtitles.sourcesLoaded(
        sources,
        offset: Duration.zero,
        targetLang: 'en',
        nativeLang: 'ar',
        mediaId: 'film',
      );

  Future<void> pump(WidgetTester tester, {bool discovering = false}) =>
      tester.pumpWidget(
        BlocProvider.value(
          value: subtitles,
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: PreWatch(
                  cues: subtitles.state.cues,
                  discovering: discovering,
                  player: player,
                  targetLang: 'en',
                  nativeLang: 'ar',
                  onRetrySubtitles: () => retries++,
                  onSource: picks.add,
                  onAnswer: (_, _) {},
                  onStart: () {},
                  onSettings: () {},
                  onRestartAnalysis: () {},
                  onStartTranscription: () {},
                  onCancelTranscription: () {},
                  whisperModel: 'small',
                  onWhisperModel: (_) {},
                ),
              ),
            ),
          ),
        ),
      );

  AppLocalizations l10n(WidgetTester tester) =>
      AppLocalizations.of(tester.element(find.byType(PreWatch)));

  void expectLoading(WidgetTester tester) {
    expect(find.text(l10n(tester).noSubtitlesInLanguage), findsNothing);
    expect(find.text(l10n(tester).makeSubtitles), findsNothing);
    expect(find.text(l10n(tester).loadingSubtitles), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  }

  testWidgets('does not offer Whisper before track discovery finishes', (
    tester,
  ) async {
    await pump(tester, discovering: true);
    expectLoading(tester);
  });

  testWidgets('existing subtitles still loading do not offer Whisper', (
    tester,
  ) async {
    unawaited(discover([source]));
    await pump(tester);
    expectLoading(tester);
  });

  testWidgets('loaded cues awaiting a deck do not offer Whisper', (
    tester,
  ) async {
    unawaited(discover([source]));
    await pump(tester);
    pending.add(
      Right(
        SubtitleLoadUpdate(
          sourceId: 1,
          cues: [Cue(0, Duration.zero, const Duration(seconds: 1), 'Hello')],
          isComplete: true,
          progress: 1,
        ),
      ),
    );
    await tester.pump();

    expect(find.text(l10n(tester).makeSubtitles), findsNothing);
    expect(find.text(l10n(tester).wordsShowUpHere), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('a track still being read shows its share, not a Whisper offer', (
    tester,
  ) async {
    unawaited(discover([source]));
    await pump(tester);
    // This update has made progress but contains no cues.
    pending.add(
      const Right(
        SubtitleLoadUpdate(cues: [], isComplete: false, progress: 0.25),
      ),
    );
    await tester.pump();

    expect(find.text(l10n(tester).makeSubtitles), findsNothing);
    expect(find.text(l10n(tester).preparingSubtitles(25)), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0.25,
    );

    // A later update completes the track.
    pending.add(
      const Right(
        SubtitleLoadUpdate(
          sourceId: 1,
          cues: [Cue(0, Duration.zero, Duration(seconds: 1), 'Hello')],
          isComplete: true,
          progress: 1,
          readThrough: Duration(minutes: 1),
        ),
      ),
    );
    await tester.pump();
  });

  testWidgets('a track read past the playhead stops showing its share', (
    tester,
  ) async {
    unawaited(discover([source]));
    await pump(tester);
    pending.add(
      const Right(
        SubtitleLoadUpdate(
          cues: [Cue(0, Duration.zero, Duration(seconds: 1), 'Hello')],
          isComplete: false,
          progress: 0.25,
          readThrough: Duration(minutes: 1),
        ),
      ),
    );
    await tester.pump();

    // The read covers the playhead before the full track is available.
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text(l10n(tester).preparingSubtitles(25)), findsNothing);
    expect(find.text(l10n(tester).wordsShowUpHere), findsOneWidget);
    expect(find.text(l10n(tester).makeSubtitles), findsNothing);

    // A later update completes the track for deck creation.
    pending.add(
      const Right(
        SubtitleLoadUpdate(
          sourceId: 1,
          cues: [Cue(1, Duration(seconds: 2), Duration(seconds: 3), 'More')],
          isComplete: true,
          progress: 1,
          readThrough: Duration(minutes: 2),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('failed extraction shows its error and a retry, not Whisper', (
    tester,
  ) async {
    unawaited(discover([source]));
    await pump(tester);
    pending.add(const Left(UnexpectedFailure(message: 'Extraction failed')));
    await tester.pump();

    expect(find.text(l10n(tester).makeSubtitles), findsNothing);
    expect(
      find.text(l10n(tester).couldntLoadSubtitles('Extraction failed')),
      findsOneWidget,
    );
    await tester.tap(find.text(l10n(tester).tryAgain));
    expect(retries, 1);
  });

  testWidgets('offers Whisper only after discovery finds no target subtitles', (
    tester,
  ) async {
    await pump(tester, discovering: true);
    expectLoading(tester);
    await discover([]);
    await pump(tester);

    expect(find.text(l10n(tester).loadingSubtitles), findsNothing);
    expect(find.text(l10n(tester).noSubtitlesInLanguage), findsOneWidget);
    expect(find.text(l10n(tester).makeSubtitles), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an empty subtitle track can fall back to speech recognition', (
    tester,
  ) async {
    unawaited(discover([source]));
    await pump(tester);
    pending.add(
      const Right(
        SubtitleLoadUpdate(
          sourceId: 1,
          cues: [],
          isComplete: true,
          progress: 1,
        ),
      ),
    );
    await tester.pump();

    expect(find.text(l10n(tester).loadingSubtitles), findsNothing);
    expect(find.text(l10n(tester).makeSubtitles), findsOneWidget);
  });

  testWidgets('a film with several subtitle tracks is asked which one', (
    tester,
  ) async {
    unawaited(discover([source, otherSource]));
    await pump(tester);

    final picker = find.byType(DropdownButton<SubtitleSource>);
    expect(picker, findsOneWidget);

    await tester.tap(picker);
    // The preparing line's bar never stops, so the menu's own opening is what
    // is waited for here rather than a quiet frame.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('spa · subrip'));
    await tester.pump();
    await subtitles.selectSource(otherSource);
    await tester.pump();

    expect(picks, [otherSource]);
    expect(find.text(l10n(tester).subtitles), findsOneWidget);
  });

  testWidgets('one line of subtitles and one track of sound offer no choice', (
    tester,
  ) async {
    unawaited(discover([source]));
    player.report(
      audioTracks: const [PlayerTrack(id: '1', language: 'eng')],
    );
    await pump(tester);

    expect(find.byType(DropdownButton<SubtitleSource>), findsNothing);
    expect(find.byType(DropdownButton<PlayerTrack>), findsNothing);
  });

  testWidgets('a film defaults to its best target-language audio track', (
    tester,
  ) async {
    unawaited(discover([source]));
    player.report(
      audioTracks: const [
        PlayerTrack(
          id: 'commentary',
          language: 'eng',
          title: 'English Commentary by Director',
        ),
        PlayerTrack(
          id: 'main',
          language: 'eng',
          title: 'English',
          channels: 6,
          isDefault: true,
        ),
        PlayerTrack(id: 'native', language: 'ara'),
      ],
    );

    await pump(tester);
    await tester.pump();

    expect(player.audioTrack, 'main');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a film with several audio tracks is asked which one', (
    tester,
  ) async {
    unawaited(discover([source]));
    player.report(
      audioTracks: const [
        PlayerTrack(id: '1', language: 'eng'),
        PlayerTrack(id: '2', language: 'jpn'),
      ],
    );
    await pump(tester);

    final picker = find.byType(DropdownButton<PlayerTrack>);
    expect(picker, findsOneWidget);

    await tester.tap(picker);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('jpn'));
    await tester.pump();

    expect(player.audioTrack, '2');
    expect(find.text(l10n(tester).audio), findsOneWidget);
  });
}
