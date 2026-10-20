import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';
import 'package:learnflex/features/chat/domain/entities/ask_about.dart';
import 'package:learnflex/features/chat/domain/entities/chat_message.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';

/// One thing in the panel's single chronological stream: a word card, a word
/// heard again, or a line of the conversation. Entries are values — the feed
/// only appends, and never edits one in place, so a rebuild always draws the
/// list that is in the state.
sealed class FeedEntry extends Equatable {
  const FeedEntry();

  @override
  List<Object?> get props => const [];
}

/// A word card: still being made, failed, or there.
final class CardEntry extends FeedEntry {
  const CardEntry({
    required this.cue,
    required this.word,
    this.key,
    this.card,
    this.error,
    this.saved = false,
    this.rejected,
  });

  /// The line the word was heard in, which the card shows and replaying returns to.
  final Cue cue;

  /// The term as it was written in [cue]. It stands in for the card's own term
  /// while the card is being made.
  final String word;

  /// What the card is cached under, and what "already saved" is remembered for.
  /// Null when no subtitle source was loaded, so no card can be made for it.
  final WordCardKey? key;

  final WordCard? card;
  final String? error;

  /// Whether the card is in the learner's vocabulary. It is the entry's own
  /// flag, not the card's, because saving one copy of a card must not quietly
  /// mark every other copy of it.
  final bool saved;

  /// The translation the learner did not understand, when they asked for a
  /// clearer one. The card is being made again with it, and "Try again" asks
  /// the same.
  final String? rejected;

  CardEntry copyWith({
    Object? card = unset,
    Object? error = unset,
    Object? saved = unset,
    Object? rejected = unset,
  }) => CardEntry(
    cue: cue,
    word: word,
    key: key,
    card: identical(card, unset) ? this.card : card as WordCard?,
    error: identical(error, unset) ? this.error : error as String?,
    saved: identical(saved, unset) ? this.saved : saved as bool,
    rejected: identical(rejected, unset) ? this.rejected : rejected as String?,
  );

  @override
  List<Object?> get props => [cue, word, key, card, error, saved, rejected];
}

/// A word heard again in a later line: a chip saying so, not the card again.
final class SeenEntry extends FeedEntry {
  const SeenEntry(this.cue, this.term);

  final Cue cue;
  final String term;

  @override
  List<Object?> get props => [cue, term];
}

/// A line of the conversation, the answer streaming in until it is whole.
final class ChatEntry extends FeedEntry {
  const ChatEntry(
    this.message, {
    this.askingAbout,
    this.streaming = false,
    this.error,
  });

  final ChatMessage message;

  /// What this question is about, when it came from a selection or a card. The
  /// bubble draws it under the question in the interface's own words; the model
  /// is told about it in [AskAbout.selection].
  final AskAbout? askingAbout;

  final bool streaming;
  final String? error;

  ChatEntry copyWith({String? text, Object? error = unset, bool? streaming}) =>
      ChatEntry(
        ChatMessage(message.role, text ?? message.text),
        askingAbout: askingAbout,
        streaming: streaming ?? this.streaming,
        error: identical(error, unset) ? this.error : error as String?,
      );

  @override
  List<Object?> get props => [message, askingAbout, streaming, error];
}

/// Which half of the feed the panel is showing.
enum FeedTab {
  /// Everything, cards and conversation together: what the feed is.
  feed,
  cards,
  chat;

  /// Whether [entry] belongs on this tab. The feed takes everything and the
  /// other two take their own half of it.
  bool takes(FeedEntry entry) => switch (this) {
    FeedTab.feed => true,
    FeedTab.cards => entry is! ChatEntry,
    FeedTab.chat => entry is ChatEntry,
  };
}
