import 'package:get_it/get_it.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/settings/data/interface_language_api_repository.dart';
import 'package:learnflex/features/settings/domain/repositories/interface_language_repository.dart';
import 'package:learnflex/features/settings/presentation/cubit/interface_language_cubit.dart';

/// Registers the interface language's repository and its cubit.
///
/// The cubit is a singleton: an app has one interface language, `main` loads it
/// before the first frame, and the whole tree listens to the same one.
void registerSettingsFeature(GetIt sl) {
  sl.registerLazySingleton<InterfaceLanguageRepository>(
    () => InterfaceLanguageApiRepository(sl<SidecarClient>()),
  );
  sl.registerLazySingleton(
    () => InterfaceLanguageCubit(sl<InterfaceLanguageRepository>()),
  );
}
