import 'package:equatable/equatable.dart';

/// Who said a message: the learner's own question, or the answer to it.
enum ChatRole { user, assistant }

/// One line of the conversation about the film being watched.
class ChatMessage extends Equatable {
  const ChatMessage(this.role, this.text);

  const ChatMessage.user(this.text) : role = ChatRole.user;

  const ChatMessage.assistant(this.text) : role = ChatRole.assistant;

  final ChatRole role;
  final String text;

  @override
  List<Object?> get props => [role, text];
}
