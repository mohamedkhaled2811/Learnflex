import 'package:equatable/equatable.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';

/// Where a deck has got to.
///
/// [starting] is the app's own value before anything has answered; the rest are
/// the sidecar's.
enum DeckStatus {
  starting,
  preparing,
  quiz,
  translating,
  done,
  failed,
  cancelled;

  /// A status the app does not write is read as [quiz]: the deck exists and is
  /// working through its cards, which is what every mid-deck status is.
  static DeckStatus fromWire(String? wire) => switch (wire) {
    'preparing' => DeckStatus.preparing,
    'translating' => DeckStatus.translating,
    'done' => DeckStatus.done,
    'failed' => DeckStatus.failed,
    'cancelled' => DeckStatus.cancelled,
    _ => DeckStatus.quiz,
  };

  /// The name the sidecar stores this status under. [starting] has none: it is
  /// the app's own value before anything has answered.
  String get wire => name;

  /// Whether the deck has stopped, one way or another. What it saved stays.
  bool get finished =>
      this == DeckStatus.done ||
      this == DeckStatus.failed ||
      this == DeckStatus.cancelled;

  /// Whether cards are still being found, so the stream has to be listened to
  /// before anything is asked for.
  bool get isPreparing =>
      this == DeckStatus.starting || this == DeckStatus.preparing;
}

/// A deck the learner is working through.
class DeckStart extends Equatable {
  const DeckStart({required this.deckId, required this.status});

  final int deckId;
  final DeckStatus status;

  /// The one status that says to listen for events before asking for anything.
  /// Every other one is already answered, so the cards can be asked for at once.
  bool get isPreparing => status.isPreparing;

  @override
  List<Object?> get props => [deckId, status];
}

/// What one answer holds: everything the pre-watch screen draws at once.
class DeckSnapshot extends Equatable {
  const DeckSnapshot({
    required this.status,
    required this.progress,
    this.cards = const [],
    this.comprehension,
  });

  final DeckStatus status;

  /// How far the words step has got, 0 to 1.
  final double progress;

  /// The cards saved so far, translated or not.
  final List<WordCard> cards;

  /// Null until the words step is saved — before that there is nothing to
  /// estimate comprehension from.
  final Comprehension? comprehension;

  @override
  List<Object?> get props => [status, progress, cards, comprehension];
}

/// How much of the film the learner understands, as the sidecar counts it:
/// every content word in the source, and how often the rare ones are heard.
class Comprehension extends Equatable {
  const Comprehension({required this.total, this.rare = const {}});

  /// How many content words the source has.
  final int total;

  /// Rare lemma to how many times it is heard. A lemma absent from here is not
  /// one of the rare words, so it is not counted against the learner.
  final Map<String, int> rare;

  @override
  List<Object?> get props => [total, rare];
}

/// One line of a deck's stream, which says what kind of thing it is.
///
/// The three kinds are the sidecar's own: the latest progress is held for a late
/// listener, cards arrive in batches, and one final status ends the stream —
/// with an `error` when the job failed.
sealed class DeckEvent extends Equatable {
  const DeckEvent();
}

/// How far the running step has got.
final class DeckProgress extends DeckEvent {
  const DeckProgress(this.progress);

  final double progress;

  @override
  List<Object?> get props => [progress];
}

/// Cards the sidecar saved since the last batch.
final class DeckCardsSaved extends DeckEvent {
  const DeckCardsSaved(this.cards);

  final List<WordCard> cards;

  @override
  List<Object?> get props => [cards];
}

/// The deck has stopped, or said where it is.
final class DeckStatusChanged extends DeckEvent {
  const DeckStatusChanged({this.status, this.error});

  /// Null when the stream opened on an idle deck, which says a status but no
  /// progress of its own.
  final DeckStatus? status;

  /// Why it stopped, when it stopped badly.
  final String? error;

  @override
  List<Object?> get props => [status, error];
}
