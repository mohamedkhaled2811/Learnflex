import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/chat/data/chat_dto.dart';
import 'package:learnflex/features/chat/domain/repositories/chat_repository.dart';

void main() {
  test('a piece of the answer is drawn', () {
    final delta = ChatEventDto.fromJson(const {'delta': 'the word '}).toDelta();

    expect(delta, const AnswerPiece('the word '));
  });

  test('the sidecar\'s own error ends the answer and says why', () {
    final delta = ChatEventDto.fromJson(const {
      'error': 'the model is not ready',
    }).toDelta();

    expect(delta, const AnswerFailed('the model is not ready'));
  });

  test('the end of the answer draws nothing', () {
    expect(
      ChatEventDto.fromJson(const {'done': true}).toDelta(),
      const AnswerPiece(''),
    );
  });

  test('and neither does a kind of event this app does not know', () {
    // The stream ending is what ends the answer, so an event the sidecar grows
    // contributes nothing rather than reaching the bubbles.
    expect(
      ChatEventDto.fromJson(const {'type': 'citation', 'url': 'x'}).toDelta(),
      const AnswerPiece(''),
    );
  });

  test('the three kinds are told apart by what is on the line', () {
    expect(
      ChatEventDto.fromJson(const {'delta': 'a'}),
      isA<ChatPieceEventDto>().having((e) => e.text, 'text', 'a'),
    );
    expect(
      ChatEventDto.fromJson(const {'error': 'no'}),
      isA<ChatFailureEventDto>().having((e) => e.message, 'message', 'no'),
    );
    expect(
      ChatEventDto.fromJson(const {'done': true}),
      isA<ChatEndedEventDto>(),
    );
  });
}
