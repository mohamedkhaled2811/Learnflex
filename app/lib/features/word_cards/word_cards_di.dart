import 'package:get_it/get_it.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/word_cards/data/deck_api_repository.dart';
import 'package:learnflex/features/word_cards/data/word_cards_api_repository.dart';
import 'package:learnflex/features/word_cards/domain/repositories/deck_repository.dart';
import 'package:learnflex/features/word_cards/domain/repositories/word_card_repository.dart';

/// Registers what the word-card feature reads and writes. The repository is a
/// singleton because its cache is what stops the same word in the same line from
/// being asked of the model twice.
void registerWordCardsFeature(GetIt sl) {
  sl
    ..registerLazySingleton<WordCardsApiRepository>(
      () => WordCardsApiRepository(sl<SidecarClient>()),
    )
    ..registerLazySingleton<WordCardRepository>(
      () => sl<WordCardsApiRepository>(),
    )
    ..registerLazySingleton<DeckRepository>(
      () => DeckApiRepository(sl<SidecarClient>()),
    );
}
