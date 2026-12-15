import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/chat/domain/entities/ask_about.dart';
import 'package:learnflex/features/chat/domain/repositories/chat_repository.dart';
import 'package:learnflex/features/chat/domain/usecases/ask_question.dart';
import 'package:learnflex/features/feed/presentation/feed_labels.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/l10n/app_localizations_ar.dart';
import 'package:mocktail/mocktail.dart';

class FakeChat extends Mock implements ChatRepository {}

final arabic = AppLocalizationsAr();

void main() {
  late FakeChat chat;
  late AskQuestion ask;

  setUpAll(
    () => registerFallbackValue(
      const AskRequest(
        mediaId: 'm',
        sourceId: 1,
        position: Duration.zero,
        question: 'q',
      ),
    ),
  );

  setUp(() {
    chat = FakeChat();
    ask = AskQuestion(chat);
    when(() => chat.ask(any())).thenAnswer((_) => const Stream.empty());
  });

  Future<AskRequest> asked({
    String mediaId = 'm1',
    int? sourceId = 7,
    Duration position = const Duration(seconds: 30),
    String question = 'what happened?',
    AskAbout? about,
    List<Cue> cues = const [],
  }) async {
    await ask(
      mediaId: mediaId,
      sourceId: sourceId,
      position: position,
      question: question,
      about: about,
      cues: cues,
    ).drain<void>();
    return verify(() => chat.ask(captureAny())).captured.single as AskRequest;
  }

  test(
    'the question names the file, the line, the place and the question',
    () async {
      expect(
        await asked(
          about: const AskAbout(words: 'reckless', line: 'line 3'),
        ),
        const AskRequest(
          mediaId: 'm1',
          sourceId: 7,
          position: Duration(seconds: 30),
          question: 'what happened?',
          selection: 'reckless — in "line 3"',
        ),
      );
    },
  );

  test(
    'the position is cue time, and zero before the start of the cues',
    () async {
      expect(
        (await asked(position: const Duration(milliseconds: -400))).position,
        Duration.zero,
      );
      expect(
        (await asked(position: const Duration(milliseconds: 400))).position,
        const Duration(milliseconds: 400),
      );
    },
  );

  test('a line that is not there is asked for as none', () async {
    expect((await asked(sourceId: null)).sourceId, isNull);
  });

  test('a question about nothing is asked with no selection', () async {
    expect((await asked()).selection, isNull);
  });

  // One line every 2 s, each naming its index.
  List<Cue> scene() => [
    for (var i = 0; i < 60; i++)
      Cue(
        i,
        Duration(seconds: i * 2),
        Duration(seconds: i * 2) + const Duration(seconds: 1),
        'line $i says something',
      ),
  ];

  test(
    'the context holds the line on screen at ask time, not an older one',
    () async {
      // The learner picked a word in line 0 earlier; playback has moved on
      // and line 5 (20 s) is what is shown when the question is asked.
      final request = await asked(
        cues: scene(),
        position: const Duration(seconds: 11),
        about: const AskAbout(
          words: 'something',
          line: 'line 0 says something',
        ),
      );

      expect(
        request.context.map((cue) => cue.index),
        containsAllInOrder([3, 4, 5, 6, 7, 8]),
      );
      expect(request.context.last.text, isNot('line 0 says something'));
    },
  );

  test('asking again after the cues advance anchors on the new line', () async {
    final cues = scene();

    final first = await asked(
      cues: cues,
      position: const Duration(seconds: 11),
    );
    clearInteractions(chat);
    when(() => chat.ask(any())).thenAnswer((_) => const Stream.empty());
    final second = await asked(
      cues: cues,
      position: const Duration(seconds: 101),
    );

    expect(first.context.map((cue) => cue.index), contains(5));
    expect(first.context.map((cue) => cue.index), isNot(contains(20)));
    expect(second.context.map((cue) => cue.index), contains(50));
    expect(second.context.map((cue) => cue.index), isNot(contains(5)));
  });

  test('seeking back before asking anchors on the seek target', () async {
    final request = await asked(
      cues: scene(),
      position: const Duration(seconds: 3),
    );

    expect(request.context.map((cue) => cue.index), contains(1));
    expect(request.context.map((cue) => cue.index), isNot(contains(20)));
  });

  test('with no subtitle loaded the question goes with no context', () async {
    final request = await asked(position: const Duration(seconds: 11));

    expect(request.context, isEmpty);
    expect(request.question, 'what happened?');
  });

  test('what the model is told is not what the learner reads', () {
    const about = AskAbout(words: 'Reckless', line: 'line 3');

    // The chip over the ask box, in Arabic. This is the string that used to be sent.
    expect(aboutLabel(arabic, about), 'Reckless — في «line 3»');
    expect(about.selection, 'Reckless — in "line 3"');
    expect(about.selection, isNot(contains('في')));
  });

  test('the answer comes back as a stream of what arrived', () async {
    when(() => chat.ask(any())).thenAnswer(
      (_) => Stream.fromIterable([
        Right<Failure, ChatDelta>(const AnswerPiece('She ')),
        Right<Failure, ChatDelta>(const AnswerPiece('left.')),
      ]),
    );

    expect(
      await ask(
        mediaId: 'm1',
        sourceId: 7,
        position: Duration.zero,
        question: 'q',
      ).toList(),
      [
        Right<Failure, ChatDelta>(const AnswerPiece('She ')),
        Right<Failure, ChatDelta>(const AnswerPiece('left.')),
      ],
    );
  });
}
