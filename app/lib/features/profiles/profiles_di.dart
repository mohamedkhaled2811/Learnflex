import 'package:get_it/get_it.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/profiles/data/profiles_api_repository.dart';
import 'package:learnflex/features/profiles/domain/repositories/profiles_repository.dart';
import 'package:learnflex/features/profiles/presentation/cubit/known_words_cubit.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';

/// Registers the profiles repository and its cubits.
void registerProfilesFeature(GetIt sl) {
  sl.registerLazySingleton<ProfilesRepository>(
    () => ProfilesApiRepository(sl<SidecarClient>()),
  );
  sl.registerFactory(() => ProfilesCubit(sl<ProfilesRepository>()));
  sl.registerFactory(() => KnownWordsCubit(sl<ProfilesRepository>()));
}
