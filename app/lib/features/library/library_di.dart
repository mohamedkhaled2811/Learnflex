import 'package:get_it/get_it.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/library/data/library_api_repository.dart';
import 'package:learnflex/features/library/data/media_kit_hero_preview.dart';
import 'package:learnflex/features/library/domain/repositories/library_repository.dart';
import 'package:learnflex/features/library/presentation/cubit/library_cubit.dart';
import 'package:learnflex/features/library/presentation/widgets/hero_video_preview.dart';
import 'package:learnflex/features/settings/domain/usecases/add_media_folder.dart';

/// Registers the library repository and its cubit.
void registerLibraryFeature(GetIt sl) {
  sl.registerLazySingleton<LibraryRepository>(
    () => LibraryApiRepository(sl<SidecarClient>()),
  );
  sl.registerFactory(
    () => LibraryCubit(sl<LibraryRepository>(), sl<AddMediaFolder>()),
  );
  sl.registerFactory<HeroPreviewPlayback>(() => MediaKitHeroPreviewPlayback());
}
