import 'package:equatable/equatable.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';

/// One question about the open file. [position] is how far the learner has got
/// in the cues. [context] is the window of lines assembled around the line on
/// screen at that position when the question was asked; empty when no cues
/// were loaded to assemble it from.
class AskRequest extends Equatable {
  const AskRequest({
    required this.mediaId,
    required this.sourceId,
    required this.position,
    required this.question,
    this.selection,
    this.context = const [],
  });

  final String mediaId;
  final int? sourceId;

  /// Cue time, not player time: the answer may only use the lines already heard.
  final Duration position;

  final String question;

  /// What the question is about — the words the learner picked, or a card's
  /// term — which the sidecar puts in front of the question itself.
  final String? selection;

  /// The lines around the one on screen at ask time, in cue order.
  final List<Cue> context;

  @override
  List<Object?> get props => [
    mediaId,
    sourceId,
    position,
    question,
    selection,
    context,
  ];
}

/// One event of a streaming answer: a piece of text to show, or the reason the
/// answer stopped. The sidecar's `{"done": true}` is not one of them — it only
/// ends the stream.
sealed class ChatDelta extends Equatable {
  const ChatDelta();

  @override
  List<Object?> get props => const [];
}

/// Another piece of the answer.
final class AnswerPiece extends ChatDelta {
  const AnswerPiece(this.text);

  final String text;

  @override
  List<Object?> get props => [text];
}

/// The sidecar's own error, sent where a piece of text would have been. The
/// answer ends here.
final class AnswerFailed extends ChatDelta {
  const AnswerFailed(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

/// The tutor: what the learner asks, and the answer as it arrives.
abstract interface class ChatRepository {
  /// The answer to [request] as it is written. The stream ends when the answer
  /// is over; a failure that ended it — the sidecar's own error, or the request
  /// never getting through — is the last thing on it, as a [Result], rather than
  /// an error thrown at the listener.
  Stream<Result<ChatDelta>> ask(AskRequest request);
}
