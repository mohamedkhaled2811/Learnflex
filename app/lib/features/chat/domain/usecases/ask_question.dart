import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/chat/domain/repositories/chat_repository.dart';

/// Asks a question about the film being watched, and streams the answer back.
///
/// The decision it holds is the position the answer is built from. The sidecar
/// may only use the lines already heard, so what it is given has to be *cue*
/// time and not player time: the player reports how far playback has got, and
/// the cues run a known distance ahead of the audio. Playback before the start
/// of the cues — the learner seeks back and the shift is still positive — would
/// otherwise be sent as a negative position the sidecar has no line for.
class AskQuestion {
  const AskQuestion(this._chat);

  final ChatRepository _chat;

  Stream<Result<ChatDelta>> call({
    required String mediaId,
    required int? sourceId,
    required Duration position,
    required String question,
    String? selection,
  }) => _chat.ask(
    AskRequest(
      mediaId: mediaId,
      sourceId: sourceId,
      position: position.isNegative ? Duration.zero : position,
      question: question,
      selection: selection,
    ),
  );
}
