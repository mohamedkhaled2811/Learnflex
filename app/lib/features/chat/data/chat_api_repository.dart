import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/failure_mapper.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/chat/domain/repositories/chat_repository.dart';

/// [ChatRepository] over the sidecar's `POST /chat`, which streams its answer
/// as Server-Sent Events: `{"delta"}` for each piece, then `{"done"}` or
/// `{"error"}`.
///
/// The stream is not closed by asking. A request whose answer is interrupted
/// leaves the connection open, so [ask] maps every way this can fail — the
/// transport, the status, a malformed event — onto the stream as the last
/// [Result], and nothing above `data/` ever has to catch one.
class ChatApiRepository implements ChatRepository {
  ChatApiRepository(this._sidecar);

  final SidecarClient _sidecar;

  @override
  Stream<Result<ChatDelta>> ask(AskRequest request) async* {
    try {
      await for (final event in _sidecar.events(
        '/chat',
        body: _wire(request),
      )) {
        yield Right(_deltaOf(event));
      }
    } catch (error) {
      yield Left(toFailure(error) ?? UnexpectedFailure(message: '$error'));
    }
  }

  static Map<String, dynamic> _wire(AskRequest request) => {
    'media_id': request.mediaId,
    'source_id': request.sourceId,
    'position_ms': request.position.inMilliseconds,
    'question': request.question,
    'selection': request.selection,
  };

  /// The one event of an answer that is neither a piece nor an error is the end
  /// of it; nothing is drawn for that.
  static ChatDelta _deltaOf(Map<String, dynamic> event) => switch (event) {
    {'error': final String message} => AnswerFailed(message),
    {'delta': final String text} => AnswerPiece(text),
    _ => const AnswerPiece(''),
  };
}
