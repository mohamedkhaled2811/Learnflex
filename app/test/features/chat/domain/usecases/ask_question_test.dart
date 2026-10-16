import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/chat/domain/entities/ask_about.dart';
import 'package:learnflex/features/chat/domain/repositories/chat_repository.dart';
import 'package:learnflex/features/chat/domain/usecases/ask_question.dart';
import 'package:learnflex/features/feed/presentation/feed_labels.dart';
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
  }) async {
    await ask(
      mediaId: mediaId,
      sourceId: sourceId,
      position: position,
      question: question,
      about: about,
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
