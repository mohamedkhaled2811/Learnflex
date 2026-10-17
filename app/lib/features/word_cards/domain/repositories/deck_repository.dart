import 'dart:async';

import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/word_cards/domain/entities/deck.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';

/// The pre-watch analysis of one subtitle source: the deck of cards the sidecar
/// builds for it, the events that say how that is going, and the learner's
/// answers.
abstract interface class DeckRepository {
  /// Starts — or resumes — the deck for [sourceId]. What comes back is the deck
  /// and where it stands; the cards are asked for separately.
  Future<Result<DeckStart>> start(int sourceId);

  /// Everything known about [deckId] in one answer: where it is, how far it has
  /// got, and the cards saved so far.
  Future<Result<DeckSnapshot>> snapshot(int deckId);

  /// What [deckId] does next, as it happens. Cards saved before this is
  /// listened to come from [snapshot]; a subscriber that connects late is sent
  /// the latest progress first.
  Stream<Result<DeckEvent>> events(int deckId);

  /// The quiz is over: translate the cards the learner marked unknown.
  Future<Result<Unit>> translate(int deckId);

  /// Stops the job. What is saved stays, and the next [start] resumes it.
  Future<Result<Unit>> cancel(int deckId);

  /// What the learner said about one word.
  Future<Result<Unit>> answer(String lemma, WordStatus status);
}
