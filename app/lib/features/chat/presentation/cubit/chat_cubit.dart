import 'dart:async';

import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/state/app_cubit.dart';
import 'package:learnflex/features/chat/domain/entities/ask_about.dart';
import 'package:learnflex/features/chat/domain/repositories/chat_repository.dart';
import 'package:learnflex/features/chat/domain/usecases/ask_question.dart';
import 'package:learnflex/features/chat/presentation/cubit/chat_state.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';

/// The answer being written to the question the learner just asked.
///
/// It owns the answer and nothing else: which side of the panel is open, what
/// the learner has picked in the subtitles and what the feed has said all stay
/// in the feed, and this cubit is told about them rather than reaching for
/// them.
class ChatCubit extends AppCubit<ChatState> {
  ChatCubit(this._ask) : super(const ChatState());

  final AskQuestion _ask;
  StreamSubscription<Result<ChatDelta>>? _answer;

  /// Asks [question] about the open file, from [position] in the cues, about
  /// [about] when the learner picked something in the scene. [cues] are the
  /// loaded lines the answer's context is assembled from around the line on
  /// screen at [position]. A question asked while an answer is still coming
  /// is dropped: the two would write into the same bubble.
  void ask({
    required String mediaId,
    required int? sourceId,
    required Duration position,
    required String question,
    AskAbout? about,
    List<Cue> cues = const [],
  }) {
    if (isClosed || state.isAsking) return;
    unawaited(_answer?.cancel());
    emit(const ChatState(isAsking: true));

    _answer =
        _ask(
          mediaId: mediaId,
          sourceId: sourceId,
          position: position,
          question: question,
          about: about,
          cues: cues,
        ).listen(
          _onAnswer,
          onError: _onFailure,
          onDone: _onEnd,
          cancelOnError: true,
        );
  }

  void _onAnswer(Result<ChatDelta> answer) {
    if (isClosed) return;
    switch (answer) {
      case Left(value: final failure):
        _fail(failure.message);
      case Right(value: final delta):
        switch (delta) {
          case AnswerPiece(:final text):
            emit(state.copyWith(answer: state.answer + text));
          case AnswerFailed(:final message):
            _fail(message);
        }
    }
  }

  void _onFailure(Object error) =>
      _fail(error is Failure ? error.message : '$error');

  /// The sidecar closed the stream without an error: the answer is whole.
  void _onEnd() {
    if (isClosed) return;
    emit(state.copyWith(isAsking: false));
  }

  void _fail(String message) {
    if (isClosed) return;
    emit(ChatState(answer: state.answer, error: message));
  }

  @override
  Future<void> close() async {
    await _answer?.cancel();
    return super.close();
  }
}
