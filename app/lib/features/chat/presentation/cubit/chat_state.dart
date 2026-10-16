import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';

/// The answer being written: whether one is being asked for, what has arrived
/// of it so far, and why it stopped when it stopped.
class ChatState extends Equatable {
  const ChatState({this.isAsking = false, this.answer = '', this.error});

  final bool isAsking;

  /// The whole answer so far, not just the last piece: it is held as one string
  /// so a late piece cannot arrive out of order and leave a gap.
  final String answer;

  /// The sidecar's own reason for not answering, when there was one.
  final String? error;

  ChatState copyWith({bool? isAsking, String? answer, Object? error = unset}) =>
      ChatState(
        isAsking: isAsking ?? this.isAsking,
        answer: answer ?? this.answer,
        error: identical(error, unset) ? this.error : error as String?,
      );

  @override
  List<Object?> get props => [isAsking, answer, error];
}
