import 'package:learnflex/features/word_cards/data/word_card_dto.dart';
import 'package:learnflex/features/word_cards/domain/entities/deck.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';

/// The pre-watch analysis's wire shapes: `POST /decks/start`,
/// `GET /decks/{id}/cards`, and the `GET /decks/{id}/events` stream.
///
/// They live in the word-cards feature because a deck's payload is cards — the
/// sidecar's `decks` table holds nothing else the app reads.
///
/// None of these goes back out, so unlike [WordCardDto] they are not mappers:
/// each one reads once and builds the value it carries on the way in, which is
/// why [DeckCardsDto.cards] is already a `List<WordCard>`.

/// `POST /decks/start`: the deck the learner is now working through.
class DeckStartedDto {
  const DeckStartedDto({required this.deckId, required this.status});

  factory DeckStartedDto.fromJson(Map<String, dynamic> json) => DeckStartedDto(
    deckId: json['deck_id'] as int,
    status: json['status'] as String,
  );

  final int deckId;

  /// Where the deck is: preparing, quiz, translating, done, failed, cancelled.
  final String status;

  DeckStart toDomain() =>
      DeckStart(deckId: deckId, status: DeckStatus.fromWire(status));
}

/// `GET /decks/{id}/cards`: what the pre-watch screen draws in one answer.
class DeckCardsDto {
  const DeckCardsDto({
    required this.status,
    required this.progress,
    this.cards = const [],
    this.comprehension,
  });

  factory DeckCardsDto.fromJson(Map<String, dynamic> json) => DeckCardsDto(
    status: json['status'] as String,
    progress: (json['progress'] as num).toDouble(),
    cards: [
      for (final card in json['cards'] as List)
        WordCardDto.fromJson(card as Map<String, dynamic>).toDomain(),
    ],
    comprehension: switch (json['comprehension']) {
      final Map<String, dynamic> comprehension => ComprehensionDto.fromJson(
        comprehension,
      ),
      _ => null,
    },
  );

  final String status;

  /// How far the words step has got, 0 to 1.
  final double progress;

  /// The cards saved so far, translated or not.
  final List<WordCard> cards;

  /// Null until the words step is saved — before that there is nothing to
  /// estimate comprehension from.
  final ComprehensionDto? comprehension;

  DeckSnapshot toDomain() => DeckSnapshot(
    status: DeckStatus.fromWire(status),
    progress: progress,
    cards: cards,
    comprehension: comprehension?.toDomain(),
  );
}

/// What the sidecar knows about how much of the film the learner understands:
/// every content word in the source, and how often the rare ones are heard.
///
/// The estimate itself stays where it is drawn. What this holds is the sidecar's
/// answer, so a lemma can be asked about and a count read without anyone having
/// to remember which half of it is the wire's.
class ComprehensionDto {
  const ComprehensionDto({required this.total, this.unknown = const {}});

  factory ComprehensionDto.fromJson(Map<String, dynamic> json) =>
      ComprehensionDto(
        total: json['total'] as int,
        unknown: {
          for (final MapEntry(:key, :value) in (json['unknown'] as Map).entries)
            key: value as int,
        },
      );

  /// How many content words the source has.
  final int total;

  /// Rare lemma to how many times it is heard. A lemma absent from here is not
  /// one of the rare words, so it is not counted against the learner.
  final Map<String, int> unknown;

  Comprehension toDomain() => Comprehension(total: total, rare: unknown);
}

/// One `GET /decks/{id}/events` line, which says what kind of thing it is.
///
/// The three kinds are the sidecar's own (`sidecar/jobs/background_job.py`):
/// the latest progress is held for a late listener, cards arrive in batches, and
/// one final status ends the stream — with an `error` when the job failed. The
/// same status event, with no job behind it, is what an idle deck's stream opens
/// with.
sealed class DeckEventDto {
  const DeckEventDto();

  /// A kind of event the sidecar has since dropped is read as a status, which is
  /// what it was before there were events of other kinds: the screen reloads and
  /// nothing is drawn from it.
  factory DeckEventDto.fromJson(Map<String, dynamic> json) =>
      switch (json['type']) {
        'progress' => DeckProgressEventDto(
          progress: (json['progress'] as num).toDouble(),
        ),
        'cards' => DeckBatchEventDto([
          for (final card in json['cards'] as List)
            WordCardDto.fromJson(card as Map<String, dynamic>).toDomain(),
        ]),
        _ => DeckStatusEventDto(
          status: json['status'] as String?,
          error: json['error'] as String?,
        ),
      };

  DeckEvent toDomain();
}

/// How far the running step has got.
final class DeckProgressEventDto extends DeckEventDto {
  const DeckProgressEventDto({required this.progress});

  final double progress;

  @override
  DeckProgress toDomain() => DeckProgress(progress);
}

/// Cards the sidecar saved since the last batch.
final class DeckBatchEventDto extends DeckEventDto {
  const DeckBatchEventDto(this.cards);

  final List<WordCard> cards;

  @override
  DeckCardsSaved toDomain() => DeckCardsSaved(cards);
}

/// The deck has stopped: done, failed or cancelled.
final class DeckStatusEventDto extends DeckEventDto {
  const DeckStatusEventDto({required this.status, this.error});

  final String? status;

  /// Why it stopped, when it stopped badly.
  final String? error;

  @override
  DeckStatusChanged toDomain() => DeckStatusChanged(
    // An idle deck's stream opens with a status and no status of its own, so an
    // absent one stays absent rather than becoming a deck at its quiz.
    status: status == null ? null : DeckStatus.fromWire(status),
    error: error,
  );
}
