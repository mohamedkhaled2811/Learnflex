import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/chat/domain/entities/ask_about.dart';
import 'package:learnflex/features/chat/domain/repositories/chat_repository.dart';
import 'package:learnflex/features/chat/domain/usecases/ask_question.dart';
import 'package:learnflex/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:mocktail/mocktail.dart';

class FakeChat extends Mock implements ChatRepository {}

void main() {
  late FakeChat chat;
  late AskQuestion ask;
  late ChatCubit cubit;
  late StreamController<Result<ChatDelta>> answer;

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
    cubit = ChatCubit(ask);
    answer = StreamController<Result<ChatDelta>>();
    when(() => chat.ask(any())).thenAnswer((_) => answer.stream);
  });

  tearDown(() async {
    await cubit.close();
    await answer.close();
  });

  void ask_() => cubit.ask(
    mediaId: 'm1',
    sourceId: 7,
    position: const Duration(seconds: 30),
    question: 'what happened?',
  );

  test('the words the question is about go with it', () async {
    const about = AskAbout(words: 'Reckless', line: 'line 3');

    cubit.ask(
      mediaId: 'm1',
      sourceId: 7,
      position: const Duration(seconds: 30),
      question: 'what does it mean?',
      about: about,
    );
    await pumpEventQueue();

    final request =
        verify(() => chat.ask(captureAny())).captured.single as AskRequest;
    expect(request.selection, 'Reckless — in "line 3"');
  });

  test('the cues on screen at ask time go with the question', () async {
    final cues = [
      for (var i = 0; i < 10; i++)
        Cue(
          i,
          Duration(seconds: i * 2),
          Duration(seconds: i * 2) + const Duration(seconds: 1),
          'line $i',
        ),
    ];

    cubit.ask(
      mediaId: 'm1',
      sourceId: 7,
      position: const Duration(seconds: 11),
      question: 'what happened?',
      cues: cues,
    );
    await pumpEventQueue();

    final request =
        verify(() => chat.ask(captureAny())).captured.single as AskRequest;
    expect(request.context.map((cue) => cue.index), contains(5));
  });

  test('asking says so, before anything has arrived', () {
    ask_();

    expect(cubit.state.isAsking, isTrue);
    expect(cubit.state.answer, isEmpty);
    expect(cubit.state.error, isNull);
  });

  test('the answer grows by each piece, in the order they arrived', () async {
    ask_();
    answer.add(Right(const AnswerPiece('She ')));
    answer.add(Right(const AnswerPiece('left.')));

    await pumpEventQueue();

    expect(cubit.state.answer, 'She left.');
    expect(cubit.state.isAsking, isTrue);
  });

  test('the stream ending is the answer being whole', () async {
    ask_();
    answer.add(Right(const AnswerPiece('She left.')));
    await pumpEventQueue();
    await answer.close();

    await pumpEventQueue();

    expect(cubit.state.answer, 'She left.');
    expect(cubit.state.isAsking, isFalse);
  });

  test("the sidecar's own error ends the answer and says why", () async {
    ask_();
    answer.add(Right(const AnswerPiece('She ')));
    answer.add(Right(const AnswerFailed('the model gave up')));
    await pumpEventQueue();

    expect(cubit.state.answer, 'She ');
    expect(cubit.state.error, 'the model gave up');
    expect(cubit.state.isAsking, isFalse);
  });

  test(
    'a request that never got through is a failure with its own message',
    () async {
      ask_();
      answer.add(const Left(NetworkFailure(message: 'nothing listening')));

      await pumpEventQueue();

      expect(cubit.state.error, 'nothing listening');
      expect(cubit.state.isAsking, isFalse);
    },
  );

  test('an error thrown at the listener is not allowed past it', () async {
    ask_();
    answer.addError(const NetworkFailure(message: 'the connection dropped'));

    await pumpEventQueue();

    expect(cubit.state.error, 'the connection dropped');
    expect(cubit.state.isAsking, isFalse);
  });

  test('a question asked while an answer is coming is dropped', () async {
    ask_();
    ask_();

    verify(() => chat.ask(any())).called(1);
    expect(cubit.state.isAsking, isTrue);
  });

  test('a question asked after the last one is asked again', () async {
    ask_();
    await answer.close();
    await pumpEventQueue();

    when(() => chat.ask(any())).thenAnswer((_) => const Stream.empty());
    ask_();

    verify(() => chat.ask(any())).called(2);
    expect(cubit.state.isAsking, isTrue);
  });

  test('a piece that arrives after the panel is gone is not written', () async {
    ask_();
    await cubit.close();

    answer.add(Right(const AnswerPiece('She left.')));
    await pumpEventQueue();

    expect(cubit.state.answer, isEmpty);
  });
}
