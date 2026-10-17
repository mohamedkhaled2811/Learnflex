import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';
import 'package:learnflex/features/word_cards/domain/entities/deck.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';

/// One subtitle source's pre-watch analysis: where the deck has got to, the
/// cards it has found, and what the learner has said about them.
class DeckState extends Equatable {
  const DeckState({
    this.deckId,
    this.status = DeckStatus.starting,
    this.progress = 0,
    this.error,
    this.cards = const [],
    this.answers = const {},
    this.comprehension,
  });

  /// Null until the sidecar has said which deck this is.
  final int? deckId;

  final DeckStatus status;

  /// How far the running step has got, 0 to 1.
  final double progress;

  /// Why the deck stopped, when it stopped badly.
  final String? error;

  /// The cards in the order the deck numbers them: by the line each is heard in.
  final List<WordCard> cards;

  /// What the learner said about a word, by lemma. A lemma absent from here has
  /// not been asked about.
  final Map<String, WordStatus> answers;

  /// What the sidecar counts, null until the words step is saved.
  final Comprehension? comprehension;

  /// Whether the deck has stopped. What it saved stays.
  bool get finished => status.finished;

  /// Whether cards are still being found.
  bool get preparing => status.isPreparing;

  bool isKnown(String lemma) => answers[lemma] == WordStatus.known;

  /// Cards the quiz has not asked about yet, in the order the deck numbers them.
  Iterable<WordCard> get unanswered =>
      cards.where((card) => !answers.containsKey(card.lemma));

  /// Translated cards whose word is not known: the ones the feed and the
  /// timeline show.
  Iterable<WordCard> get shown =>
      cards.where((card) => card.translated && !isKnown(card.lemma));

  /// How much of the film the learner understands, 0 to 1, or null before there
  /// is anything to work it out from.
  ///
  /// Content words already known over all content words. Words more common than
  /// the level's threshold count as known; rare ones only once the learner says
  /// so.
  double? get comprehensionEstimate {
    final counts = comprehension;
    if (counts == null || counts.total == 0) return null;
    var unknown = 0;
    for (final MapEntry(key: lemma, value: times) in counts.rare.entries) {
      if (!isKnown(lemma)) unknown += times;
    }
    return 1 - unknown / counts.total;
  }

  DeckState copyWith({
    Object? deckId = unset,
    DeckStatus? status,
    double? progress,
    Object? error = unset,
    List<WordCard>? cards,
    Map<String, WordStatus>? answers,
    Object? comprehension = unset,
  }) => DeckState(
    deckId: identical(deckId, unset) ? this.deckId : deckId as int?,
    status: status ?? this.status,
    progress: progress ?? this.progress,
    error: identical(error, unset) ? this.error : error as String?,
    cards: cards ?? this.cards,
    answers: answers ?? this.answers,
    comprehension: identical(comprehension, unset)
        ? this.comprehension
        : comprehension as Comprehension?,
  );

  @override
  List<Object?> get props => [
    deckId,
    status,
    progress,
    error,
    cards,
    answers,
    comprehension,
  ];
}
