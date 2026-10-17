import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:learnflex/core/di/injection.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/chat/chat_di.dart';
import 'package:learnflex/features/chat/domain/repositories/chat_repository.dart';
import 'package:learnflex/features/chat/domain/usecases/ask_question.dart';
import 'package:learnflex/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:learnflex/features/feed/feed_di.dart';
import 'package:learnflex/features/feed/presentation/cubit/feed_cubit.dart';
import 'package:learnflex/features/player/domain/repositories/media_repository.dart';
import 'package:learnflex/features/player/domain/repositories/player_preferences_repository.dart';
import 'package:learnflex/features/player/domain/repositories/video_file_picker.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';
import 'package:learnflex/features/player/domain/usecases/save_position.dart';
import 'package:learnflex/features/player/player_di.dart';
import 'package:learnflex/features/profiles/domain/repositories/profiles_repository.dart';
import 'package:learnflex/features/profiles/presentation/cubit/known_words_cubit.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/profiles/profiles_di.dart';
import 'package:learnflex/features/review/domain/repositories/review_repository.dart';
import 'package:learnflex/features/review/presentation/cubit/review_cubit.dart';
import 'package:learnflex/features/review/review_di.dart';
import 'package:learnflex/features/settings/domain/repositories/interface_language_repository.dart';
import 'package:learnflex/features/settings/domain/repositories/settings_repository.dart';
import 'package:learnflex/features/settings/domain/usecases/load_provider_settings.dart';
import 'package:learnflex/features/settings/domain/usecases/save_provider_settings.dart';
import 'package:learnflex/features/settings/domain/usecases/test_connection.dart';
import 'package:learnflex/features/settings/presentation/cubit/interface_language_cubit.dart';
import 'package:learnflex/features/settings/presentation/cubit/provider_settings_cubit.dart';
import 'package:learnflex/features/settings/settings_di.dart';
import 'package:learnflex/features/subtitles/subtitles_di.dart';
import 'package:learnflex/features/vocabulary/domain/repositories/vocabulary_repository.dart';
import 'package:learnflex/features/vocabulary/presentation/cubit/vocabulary_cubit.dart';
import 'package:learnflex/features/vocabulary/vocabulary_di.dart';
import 'package:learnflex/features/word_cards/domain/repositories/word_card_repository.dart';
import 'package:learnflex/features/word_cards/word_cards_di.dart';

void main() {
  tearDown(resetDependencies);

  test('sl is the shared GetIt instance', () {
    expect(sl, same(GetIt.instance));
  });

  test('resetDependencies empties the locator', () async {
    sl.registerSingleton<int>(1);

    expect(sl.isRegistered<int>(), isTrue);

    await resetDependencies();

    expect(sl.isRegistered<int>(), isFalse);
  });

  // Only the feature modules are registered here: core starts the sidecar.
  test('each feature module registers its repository and its cubits', () {
    final locator = GetIt.asNewInstance();

    registerSettingsFeature(locator);
    registerSubtitlesFeature(locator);
    registerWordCardsFeature(locator);
    registerChatFeature(locator);
    registerFeedFeature(locator);
    registerProfilesFeature(locator);
    registerVocabularyFeature(locator);
    registerReviewFeature(locator);
    registerPlayerFeature(locator);

    expect(locator.isRegistered<InterfaceLanguageRepository>(), isTrue);
    expect(locator.isRegistered<InterfaceLanguageCubit>(), isTrue);
    expect(locator.isRegistered<SettingsRepository>(), isTrue);
    expect(locator.isRegistered<LoadProviderSettings>(), isTrue);
    expect(locator.isRegistered<SaveProviderSettings>(), isTrue);
    expect(locator.isRegistered<TestConnection>(), isTrue);
    expect(locator.isRegistered<ProviderSettingsCubit>(), isTrue);
    expect(locator.isRegistered<WordCardRepository>(), isTrue);
    expect(locator.isRegistered<ChatRepository>(), isTrue);
    expect(locator.isRegistered<AskQuestion>(), isTrue);
    expect(locator.isRegistered<ChatCubit>(), isTrue);
    expect(locator.isRegistered<FeedCubit>(), isTrue);
    expect(locator.isRegistered<ProfilesRepository>(), isTrue);
    expect(locator.isRegistered<ProfilesCubit>(), isTrue);
    expect(locator.isRegistered<KnownWordsCubit>(), isTrue);
    expect(locator.isRegistered<VocabularyRepository>(), isTrue);
    expect(locator.isRegistered<VocabularyCubit>(), isTrue);
    expect(locator.isRegistered<ReviewRepository>(), isTrue);
    expect(locator.isRegistered<ReviewCubit>(), isTrue);
    expect(locator.isRegistered<VideoPlayerRepository>(), isTrue);
    expect(locator.isRegistered<MediaRepository>(), isTrue);
    expect(locator.isRegistered<PlayerPreferencesRepository>(), isTrue);
    expect(locator.isRegistered<VideoFilePicker>(), isTrue);
    expect(locator.isRegistered<SavePosition>(), isTrue);
    // A feature module registers its own things, not the core's.
    expect(locator.isRegistered<SidecarClient>(), isFalse);
  });

  test('the word cards one container is one cache, not one per visit', () {
    final locator = GetIt.asNewInstance();
    // core starts the sidecar; this module only reads it.
    locator.registerLazySingleton<SidecarClient>(
      () => SidecarClient(1234, 'token'),
    );

    registerWordCardsFeature(locator);

    expect(locator<WordCardRepository>(), same(locator<WordCardRepository>()));
  });
}
