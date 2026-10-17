import 'package:learnflex/features/chat/domain/repositories/chat_repository.dart';

/// One line of `POST /chat`'s stream.
///
/// Three shapes, and the sidecar names all three: `{"delta"}` for each piece of
/// the answer, then `{"done"}` when it is over, or `{"error"}` in place of a
/// piece when it stopped (sidecar/routes/tutor.py).
///
/// [ChatEndedEventDto] exists because the end of an answer is on the wire and
/// not in [ChatDelta]: there is nothing to draw for it. It arrives as an empty
/// piece, which is what it has always been, and saying so here means the next
/// kind of event the sidecar adds has one place to go.
sealed class ChatEventDto {
  const ChatEventDto();

  factory ChatEventDto.fromJson(Map<String, dynamic> event) => switch (event) {
    {'delta': final String text} => ChatPieceEventDto(text),
    {'error': final String message} => ChatFailureEventDto(message),
    // `{"done": true}` ends the stream; nothing is drawn for it.
    _ => const ChatEndedEventDto(),
  };

  /// What this event does to the answer being drawn.
  ChatDelta toDelta();
}

/// Another piece of the answer.
final class ChatPieceEventDto extends ChatEventDto {
  const ChatPieceEventDto(this.text);

  final String text;

  @override
  ChatDelta toDelta() => AnswerPiece(text);
}

/// The sidecar's own error, sent where a piece of text would have been.
final class ChatFailureEventDto extends ChatEventDto {
  const ChatFailureEventDto(this.message);

  final String message;

  @override
  ChatDelta toDelta() => AnswerFailed(message);
}

/// The answer is over, or this app does not know what this event is. Neither
/// draws anything, and the stream itself ending is what ends the answer.
final class ChatEndedEventDto extends ChatEventDto {
  const ChatEndedEventDto();

  @override
  ChatDelta toDelta() => const AnswerPiece('');
}
