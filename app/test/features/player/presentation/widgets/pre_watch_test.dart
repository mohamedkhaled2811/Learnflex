import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/player/presentation/widgets/pre_watch.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/loaded_cues.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/repositories/subtitle_repository.dart';
import 'package:learnflex/features/subtitles/domain/usecases/pick_default_source.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_cubit.dart';
import 'package:learnflex/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class FakeSubtitles extends Mock implements SubtitleRepository {}

class FakePicker extends Mock implements SubtitleFilePicker {}

const source = SubtitleSource(
  kind: SubtitleSourceKind.embedded,
  locator: '2',
  codec: 'subrip',
  lang: 'eng',
);

void main() {
  late FakeSubtitles repository;
  late SubtitlesCubit subtitles;
  late Completer<Result<LoadedCues>> pending;
  var retries = 0;

  setUp(() {
    repository = FakeSubtitles();
    retries = 0;
    when(
      () => repository.loadCues(
        mediaId: 'film',
        source: source,
        since: any(named: 'since'),
      ),
    ).thenAnswer((_) {
          pending = Completer<Result<LoadedCues>>();
          return pending.future;
        });
    subtitles = SubtitlesCubit(
      repository,
      FakePicker(),
      const PickDefaultSource(),
    );
  });

  tearDown(() => subtitles.close());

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
              body: PreWatch(
                cues: subtitles.state.cues,
                discovering: discovering,
                onRetrySubtitles: () => retries++,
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
    final loading = discover([source]);
    pending.complete(
      Right(
        LoadedCues(
          sourceId: 1,
          cues: [Cue(0, Duration.zero, const Duration(seconds: 1), 'Hello')],
        ),
      ),
    );
    await loading;
    await pump(tester);

    expect(find.text(l10n(tester).makeSubtitles), findsNothing);
    expect(find.text(l10n(tester).wordsShowUpHere), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('a track still being read shows its share, not a Whisper offer', (
    tester,
  ) async {
    unawaited(discover([source]));
    await pump(tester);
    pending.complete(
      const Right(
        LoadedCues(
          cues: [Cue(0, Duration.zero, Duration(seconds: 1), 'Hello')],
          ready: false,
          progress: 0.25,
        ),
      ),
    );
    await tester.pump();

    expect(find.text(l10n(tester).makeSubtitles), findsNothing);
    expect(find.text(l10n(tester).preparingSubtitles(25)), findsOneWidget);
    expect(
      tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      ).value,
      0.25,
    );

    // The rest of the track arrives on the next ask, and the asking stops.
    await tester.pump(SubtitlesCubit.pollEvery);
    pending.complete(
      const Right(
        LoadedCues(
          sourceId: 1,
          cues: [Cue(0, Duration.zero, Duration(seconds: 1), 'Hello')],
        ),
      ),
    );
    await tester.pump();
  });

  testWidgets('failed extraction shows its error and a retry, not Whisper', (
    tester,
  ) async {
    unawaited(discover([source]));
    await pump(tester);
    pending.complete(
      const Left(UnexpectedFailure(message: 'Extraction failed')),
    );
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
    final loading = discover([source]);
    pending.complete(const Right(LoadedCues(sourceId: 1, cues: [])));
    await loading;
    await pump(tester);

    expect(find.text(l10n(tester).loadingSubtitles), findsNothing);
    expect(find.text(l10n(tester).makeSubtitles), findsOneWidget);
  });
}
