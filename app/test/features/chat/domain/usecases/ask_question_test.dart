import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/chat/domain/repositories/chat_repository.dart';
import 'package:learnflex/features/chat/domain/usecases/ask_question.dart';
import 'package:mocktail/mocktail.dart';

class FakeChat extends Mock implements ChatRepository {}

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
    String? selection,
  }) async {
    await ask(
      mediaId: mediaId,
      sourceId: sourceId,
      position: position,
      question: question,
      selection: selection,
    ).drain<void>();
    return verify(() => chat.ask(captureAny())).captured.single as AskRequest;
  }

  test(
    'the question names the file, the line, the place and the question',
    () async {
      expect(
        await asked(selection: 'reckless'),
        const AskRequest(
          mediaId: 'm1',
          sourceId: 7,
          position: Duration(seconds: 30),
          question: 'what happened?',
          selection: 'reckless',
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
