import 'package:get_it/get_it.dart';
import 'package:learnflex/core/sidecar/sidecar_di.dart';
import 'package:learnflex/features/chat/chat_di.dart';
import 'package:learnflex/features/feed/feed_di.dart';
import 'package:learnflex/features/library/library_di.dart';
import 'package:learnflex/features/player/player_di.dart';
import 'package:learnflex/features/profiles/profiles_di.dart';
import 'package:learnflex/features/review/review_di.dart';
import 'package:learnflex/features/settings/settings_di.dart';
import 'package:learnflex/features/subtitles/subtitles_di.dart';
import 'package:learnflex/features/vocabulary/vocabulary_di.dart';
import 'package:learnflex/features/word_cards/word_cards_di.dart';

final GetIt sl = GetIt.instance;

/// The composition root: the sidecar, then one registration module per feature,
/// and finally a wait for every registration to finish starting.
Future<void> configureDependencies() async {
  registerSidecar(sl);
  registerSettingsFeature(sl);
  registerSubtitlesFeature(sl);
  registerWordCardsFeature(sl);
  registerChatFeature(sl);
  registerFeedFeature(sl);
  registerProfilesFeature(sl);
  registerVocabularyFeature(sl);
  registerReviewFeature(sl);
  registerLibraryFeature(sl);
  registerPlayerFeature(sl);
  await sl.allReady();
}

Future<void> resetDependencies() async {
  await sl.reset();
}
