import 'dart:async';

import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/failure_mapper.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/word_cards/data/deck_dto.dart';
import 'package:learnflex/features/word_cards/domain/entities/deck.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';
import 'package:learnflex/features/word_cards/domain/repositories/deck_repository.dart';

/// [DeckRepository] over the sidecar's deck API: the pre-watch analysis of one
/// subtitle source, and the events that say how it is going.
class DeckApiRepository implements DeckRepository {
  DeckApiRepository(this._sidecar);

  final SidecarClient _sidecar;

  @override
  Future<Result<DeckStart>> start(int sourceId) => attempt(
    () async => DeckStartedDto.fromJson(
      await _sidecar.send('POST', '/decks/start', {'source_id': sourceId}),
    ).toDomain(),
  );

  @override
  Future<Result<DeckSnapshot>> snapshot(int deckId) => attempt(
    () async => DeckCardsDto.fromJson(
      await _sidecar.send('GET', '/decks/$deckId/cards'),
    ).toDomain(),
  );

  @override
  Stream<Result<DeckEvent>> events(int deckId) async* {
    try {
      await for (final event in _sidecar.events('/decks/$deckId/events')) {
        yield Right(DeckEventDto.fromJson(event).toDomain());
      }
    } catch (error) {
      yield Left(toFailure(error) ?? UnexpectedFailure(message: '$error'));
    }
  }

  @override
  Future<Result<Unit>> translate(int deckId) => attempt(() async {
    await _sidecar.send('POST', '/decks/$deckId/translate');
    return unit;
  });

  @override
  Future<Result<Unit>> cancel(int deckId) => attempt(() async {
    await _sidecar.send('POST', '/decks/$deckId/cancel');
    return unit;
  });

  @override
  Future<Result<Unit>> answer(String lemma, WordStatus status) =>
      attempt(() async {
        await _sidecar.send('POST', '/words/status', {
          'lemma': lemma,
          'status': status.wire,
        });
        return unit;
      });
}
