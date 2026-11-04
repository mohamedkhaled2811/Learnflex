import 'package:get_it/get_it.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/settings/data/interface_language_api_repository.dart';
import 'package:learnflex/features/settings/data/media_folder_api_repository.dart';
import 'package:learnflex/features/settings/data/provider_settings_api_repository.dart';
import 'package:learnflex/features/settings/domain/repositories/interface_language_repository.dart';
import 'package:learnflex/features/settings/domain/repositories/media_folder_repository.dart';
import 'package:learnflex/features/settings/domain/repositories/settings_repository.dart';
import 'package:learnflex/features/settings/domain/usecases/add_media_folder.dart';
import 'package:learnflex/features/settings/domain/usecases/load_media_folders.dart';
import 'package:learnflex/features/settings/domain/usecases/load_provider_settings.dart';
import 'package:learnflex/features/settings/domain/usecases/remove_media_folder.dart';
import 'package:learnflex/features/settings/domain/usecases/save_provider_settings.dart';
import 'package:learnflex/features/settings/domain/usecases/test_connection.dart';
import 'package:learnflex/features/settings/presentation/cubit/interface_language_cubit.dart';
import 'package:learnflex/features/settings/presentation/cubit/media_folders_cubit.dart';
import 'package:learnflex/features/settings/presentation/cubit/provider_settings_cubit.dart';

/// Registers the settings feature's repositories and its cubits.
///
/// The interface language's cubit is a singleton: an app has one interface
/// language, `main` loads it before the first frame, and the whole tree listens
/// to the same one. The provider settings cubit belongs to one visit to the
/// dialog, so it is a factory.
void registerSettingsFeature(GetIt sl) {
  sl
    ..registerLazySingleton<InterfaceLanguageRepository>(
      () => InterfaceLanguageApiRepository(sl<SidecarClient>()),
    )
    ..registerLazySingleton(
      () => InterfaceLanguageCubit(sl<InterfaceLanguageRepository>()),
    )
    ..registerLazySingleton<SettingsRepository>(
      () => ProviderSettingsApiRepository(sl<SidecarClient>()),
    )
    ..registerLazySingleton(
      () => LoadProviderSettings(sl<SettingsRepository>()),
    )
    ..registerLazySingleton(
      () => SaveProviderSettings(sl<SettingsRepository>()),
    )
    ..registerLazySingleton(() => TestConnection(sl<SettingsRepository>()))
    ..registerLazySingleton<MediaFolderRepository>(
      () => MediaFolderApiRepository(sl<SidecarClient>()),
    )
    ..registerLazySingleton(() => LoadMediaFolders(sl<MediaFolderRepository>()))
    ..registerLazySingleton(() => AddMediaFolder(sl<MediaFolderRepository>()))
    ..registerLazySingleton(
      () => RemoveMediaFolder(sl<MediaFolderRepository>()),
    )
    ..registerFactory(
      () => ProviderSettingsCubit(
        sl<LoadProviderSettings>(),
        sl<SaveProviderSettings>(),
        sl<TestConnection>(),
      ),
    )
    ..registerFactory(
      () => MediaFoldersCubit(
        sl<LoadMediaFolders>(),
        sl<AddMediaFolder>(),
        sl<RemoveMediaFolder>(),
      ),
    );
}
