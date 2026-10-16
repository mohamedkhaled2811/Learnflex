import 'package:get_it/get_it.dart';
import 'package:learnflex/features/feed/presentation/cubit/feed_cubit.dart';
import 'package:learnflex/features/word_cards/domain/repositories/word_card_repository.dart';

/// Registers what the feed feature reads and writes. The cubit is registered
/// here and made at the tree edge, by whoever puts it above the panel.
void registerFeedFeature(GetIt sl) {
  sl.registerFactory(() => FeedCubit(sl<WordCardRepository>()));
}
