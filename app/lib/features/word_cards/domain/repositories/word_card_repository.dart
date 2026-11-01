import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';

/// The word cards the panel shows: the one made on demand for a word the
/// learner clicked, kept so that the same word in the same line is not asked of
/// the model twice.
abstract interface class WordCardRepository {
  /// The card already made for [key], or null when there is none. Reading it
  /// costs nothing; [cardFor] is what makes a card.
  WordCard? cached(WordCardKey key);

  /// The card for [key], made now or read out of the cache. Asking the model
  /// takes a few seconds, and nothing here is cached in the sidecar for a
  /// single card, so the answer is kept here for the life of the file.
  ///
  /// [rejected] is a translation the learner did not understand: the model is
  /// asked again, past the cache, for a clearer one, which then replaces it.
  Future<Result<WordCard>> cardFor(WordCardKey key, {String? rejected});

  /// Keeps [card] as the one for [key], so the next ask for that line and term
  /// answers it. This is how a card the learner has just saved comes back
  /// saying so.
  void remember(WordCardKey key, WordCard card);

  /// Forgets every card. A card is written for one learner's languages and
  /// level, so another learner gets none of them.
  void forgetAll();
}
