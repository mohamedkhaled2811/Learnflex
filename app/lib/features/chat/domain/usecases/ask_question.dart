import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/chat/domain/entities/ask_about.dart';
import 'package:learnflex/features/chat/domain/entities/chat_context.dart';
import 'package:learnflex/features/chat/domain/repositories/chat_repository.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';

/// Asks a question about the film being watched, and streams the answer back.
///
/// The decisions it holds are the position and the context, both taken at ask
/// time. The position has to be *cue* time and not player time: the player
/// reports how far playback has got, and the cues run a known distance ahead
/// of the audio. Playback before the start of the cues — the learner seeks
/// back and the shift is still positive — would otherwise be sent as a
/// negative position the sidecar has no line for. The context is the window
/// [ChatContext.at] assembles from the loaded cues around the line on screen
/// at that position, so it follows the learner wherever playback has got to
/// when the question is asked.
///
/// What the question is about goes over as [AskAbout.selection] and not as the
/// chip the learner read, which is in the language of the interface.
class AskQuestion {
  const AskQuestion(this._chat);

  final ChatRepository _chat;

  Stream<Result<ChatDelta>> call({
    required String mediaId,
    required int? sourceId,
    required Duration position,
    required String question,
    AskAbout? about,
    List<Cue> cues = const [],
  }) {
    final at = position.isNegative ? Duration.zero : position;
    return _chat.ask(
      AskRequest(
        mediaId: mediaId,
        sourceId: sourceId,
        position: at,
        question: question,
        selection: about?.selection,
        context: ChatContext.at(cues: cues, position: at).cues,
      ),
    );
  }
}
