import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/profiles/domain/entities/profile.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_state.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_cubit.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_state.dart';
import 'package:learnflex/features/subtitles/presentation/widgets/subtitle_overlay.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../support/fake_video_player.dart';

class FakeSubtitlesCubit extends MockCubit<SubtitlesState>
    implements SubtitlesCubit {}

class FakeProfilesCubit extends MockCubit<ProfilesState>
    implements ProfilesCubit {}

const line = Cue(
  0,
  Duration.zero,
  Duration(seconds: 5),
  "I'll take a rain check.",
);

void main() {
  late List<String> words, phrases;
  late int selecting;

  Future<void> pump(WidgetTester tester, [Cue cue = line]) async {
    words = [];
    phrases = [];
    selecting = 0;
    final subtitles = FakeSubtitlesCubit();
    when(() => subtitles.state).thenReturn(SubtitlesState(cues: [cue]));
    final profiles = FakeProfilesCubit();
    when(() => profiles.state).thenReturn(
      const ProfilesState(
        all: [
          Profile(
            id: 1,
            name: 'A',
            nativeLang: 'ar',
            targetLang: 'en',
            level: 'B1',
          ),
        ],
        activeId: 1,
      ),
    );
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<SubtitlesCubit>.value(value: subtitles),
          BlocProvider<ProfilesCubit>.value(value: profiles),
        ],
        child: MaterialApp(
          home: Center(
            child: SubtitleOverlay(
              player: FakeVideoPlayer()..at = const Duration(seconds: 1),
              selected: const {},
              onWord: (_, word, _, _) => words.add(word),
              onPhrase: (_, phrase) => phrases.add(phrase),
              onSelecting: () => selecting++,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('a click is one word', (tester) async {
    await pump(tester);

    await tester.tap(find.text('rain'));

    expect(words, ['rain']);
    expect(phrases, isEmpty);
    expect(selecting, 0);
  });

  testWidgets('a drag is the phrase between, as written', (tester) async {
    await pump(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);

    await mouse.down(tester.getCenter(find.text('take')));
    await mouse.moveTo(tester.getCenter(find.text('rain')));
    // Said once, as the drag first leaves its word, before anything is let go.
    expect(selecting, 1);
    await mouse.moveTo(tester.getCenter(find.text('check')));
    await mouse.up();

    expect(phrases, ['take a rain check']);
    expect(words, isEmpty);
    expect(selecting, 1);
  });

  testWidgets('words dragged over are outlined as one box', (tester) async {
    await pump(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);

    await mouse.down(tester.getCenter(find.text('take')));
    await mouse.moveTo(tester.getCenter(find.text('rain')));
    await tester.pump();

    Border? border(String word) =>
        (tester
                        .widget<DecoratedBox>(
                          find
                              .ancestor(
                                of: find.text(word),
                                matching: find.byType(DecoratedBox),
                              )
                              .first,
                        )
                        .decoration
                    as BoxDecoration)
                .border
            as Border?;

    expect(border('take')!.left, isNot(BorderSide.none));
    expect(border('take')!.right, BorderSide.none);
    expect(border('a')!.left, BorderSide.none);
    expect(border('a')!.right, BorderSide.none);
    expect(border('rain')!.left, BorderSide.none);
    expect(border('rain')!.right, isNot(BorderSide.none));
    expect(border('check'), isNull);
    await mouse.up();
  });

  testWidgets('a drag carries over a line break, read as a space', (
    tester,
  ) async {
    await pump(
      tester,
      const Cue(
        0,
        Duration.zero,
        Duration(seconds: 5),
        "I'll take a rain\ncheck on that.",
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);

    await mouse.down(tester.getCenter(find.text('check')));
    await mouse.moveTo(tester.getCenter(find.text('a')));
    await mouse.moveTo(tester.getCenter(find.text('rain')));
    await mouse.up();

    expect(phrases, ['rain check']);
    expect(words, isEmpty);
  });

  testWidgets('dragging back to the start is still a click', (tester) async {
    await pump(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);

    await mouse.down(tester.getCenter(find.text("I'll")));
    await mouse.moveTo(tester.getCenter(find.text('take')));
    await mouse.moveTo(tester.getCenter(find.text("I'll")));
    await mouse.up();

    expect(words, ["I'll"]);
    expect(phrases, isEmpty);
  });
}
