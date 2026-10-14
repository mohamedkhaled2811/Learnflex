import 'package:get_it/get_it.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/review/data/review_api_repository.dart';
import 'package:learnflex/features/review/domain/repositories/review_repository.dart';
import 'package:learnflex/features/review/presentation/cubit/review_cubit.dart';

/// Registers the review repository and the cubit of a review session.
void registerReviewFeature(GetIt sl) {
  sl.registerLazySingleton<ReviewRepository>(
    () => ReviewApiRepository(sl<SidecarClient>()),
  );
  sl.registerFactory(() => ReviewCubit(sl<ReviewRepository>()));
}
