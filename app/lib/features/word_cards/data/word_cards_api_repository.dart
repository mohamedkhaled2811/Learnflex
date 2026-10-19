import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/word_cards/data/word_card_dto.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';
import 'package:learnflex/features/word_cards/domain/repositories/word_card_repository.dart';

/// [WordCardRepository] over `POST /cards/single`, with the cards it has already
/// made in memory.
///
/// The sidecar keeps a card made for a deck, but not one made on demand, and
/// making one costs an LLM call of a few seconds — so the app holds the last
/// answers for the life of the file. A deck card the learner reads out of the
/// pre-watch analysis is not one of these: it is already written down.
class WordCardsApiRepository implements WordCardRepository {
  WordCardsApiRepository(this._sidecar);

  final SidecarClient _sidecar;
  final Map<WordCardKey, WordCard> _cache = {};

  @override
  WordCard? cached(WordCardKey key) => _cache[key];

  @override
  Future<Result<WordCard>> cardFor(WordCardKey key, {String? rejected}) async {
    final held = rejected == null ? _cache[key] : null;
    if (held != null) return Right(held);

    final result = await attempt(
      () => _sidecar
          .send('POST', '/cards/single', {
            'source_id': key.sourceId,
            'cue_index': key.cueIndex,
            'term': key.term,
            'rejected': ?rejected,
          })
          .then((json) => WordCardDto.fromJson(json).toDomain()),
    );
    // A card that could not be made is not remembered: the learner can try
    // again from the card itself, and it is the same request.
    if (result case Right(value: final card)) _cache[key] = card;
    return result;
  }

  @override
  void remember(WordCardKey key, WordCard card) => _cache[key] = card;

  @override
  void forgetAll() => _cache.clear();
}
