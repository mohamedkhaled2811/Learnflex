import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/error/sidecar_exception.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/chat/data/chat_api_repository.dart';
import 'package:learnflex/features/chat/domain/repositories/chat_repository.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:mocktail/mocktail.dart';

class FakeSidecar extends Mock implements SidecarClient {}

const request = AskRequest(
  mediaId: 'm1',
  sourceId: 7,
  position: Duration(seconds: 30),
  question: 'what happened?',
  selection: 'reckless',
);

void main() {
  late FakeSidecar sidecar;
  late ChatApiRepository repository;

  setUp(() {
    sidecar = FakeSidecar();
    repository = ChatApiRepository(sidecar);
  });

  void answering(List<Map<String, dynamic>> events) =>
      when(() => sidecar.events(any(), body: any(named: 'body')))
          .thenAnswer((_) => Stream.fromIterable(events));

  test('assembled context cues go on the wire in order', () async {
    answering(const []);
    const withContext = AskRequest(
      mediaId: 'm1',
      sourceId: 7,
      position: Duration(seconds: 30),
      question: 'who is speaking?',
      context: [
        Cue(4, Duration(seconds: 24), Duration(seconds: 26), 'Beforehand.'),
        Cue(5, Duration(seconds: 28), Duration(seconds: 30), 'On screen.'),
        Cue(6, Duration(seconds: 32), Duration(seconds: 34), 'Following.'),
      ],
    );

    await repository.ask(withContext).drain<void>();

    verify(
      () => sidecar.events(
        '/chat',
        body: {
          'media_id': 'm1',
          'source_id': 7,
          'position_ms': 30000,
          'question': 'who is speaking?',
          'selection': null,
          'context_cues': [
            {
              'index': 4,
              'start_ms': 24000,
              'end_ms': 26000,
              'text': 'Beforehand.',
            },
            {
              'index': 5,
              'start_ms': 28000,
              'end_ms': 30000,
              'text': 'On screen.',
            },
            {
              'index': 6,
              'start_ms': 32000,
              'end_ms': 34000,
              'text': 'Following.',
            },
          ],
        },
      ),
    ).called(1);
  });

  test('the question goes to the sidecar as it asked to be written', () async {
    answering(const []);

    await repository.ask(request).drain<void>();

    verify(
      () => sidecar.events(
        '/chat',
        body: {
          'media_id': 'm1',
          'source_id': 7,
          'position_ms': 30000,
          'question': 'what happened?',
          'selection': 'reckless',
        },
      ),
    ).called(1);
  });

  test('each piece of the answer is one event', () async {
    answering([
      {'delta': 'She '},
      {'delta': 'left.'},
    ]);

    expect(await repository.ask(request).toList(), [
      Right<Failure, ChatDelta>(const AnswerPiece('She ')),
      Right<Failure, ChatDelta>(const AnswerPiece('left.')),
    ]);
  });

  test("the sidecar's error is the last event, not a throw", () async {
    answering([
      {'delta': 'She '},
      {'error': 'the model gave up'},
    ]);

    expect(await repository.ask(request).toList(), [
      Right<Failure, ChatDelta>(const AnswerPiece('She ')),
      Right<Failure, ChatDelta>(const AnswerFailed('the model gave up')),
    ]);
  });

  test('the end of the answer draws nothing', () async {
    answering([
      {'delta': 'She left.'},
      {'done': true},
    ]);

    expect(await repository.ask(request).toList(), [
      Right<Failure, ChatDelta>(const AnswerPiece('She left.')),
      Right<Failure, ChatDelta>(const AnswerPiece('')),
    ]);
  });

  test(
    'a request that never gets through is a failure on the stream',
    () async {
      when(() => sidecar.events(any(), body: any(named: 'body'))).thenAnswer(
        (_) => Stream<Map<String, dynamic>>.error(
          const SidecarException(503, 'the sidecar is not ready'),
        ),
      );

      expect(await repository.ask(request).toList(), [
        const Left(
          ServerFailure(status: 503, message: 'the sidecar is not ready'),
        ),
      ]);
    },
  );
}
