import 'package:get_it/get_it.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/review/domain/repositories/review_repository.dart';
import 'package:learnflex/features/vocabulary/data/vocabulary_api_repository.dart';
import 'package:learnflex/features/vocabulary/domain/repositories/vocabulary_repository.dart';
import 'package:learnflex/features/vocabulary/presentation/cubit/vocabulary_cubit.dart';

/// Registers the vocabulary repository and the cubit of a list visit, which also
/// needs the review repository for its due count.
void registerVocabularyFeature(GetIt sl) {
  sl.registerLazySingleton<VocabularyRepository>(
    () => VocabularyApiRepository(sl<SidecarClient>()),
  );
  sl.registerFactory(
    () => VocabularyCubit(sl<VocabularyRepository>(), sl<ReviewRepository>()),
  );
}
