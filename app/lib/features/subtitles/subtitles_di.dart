import 'package:get_it/get_it.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/subtitles/data/subtitle_file_picker.dart';
import 'package:learnflex/features/subtitles/data/subtitles_api_repository.dart';
import 'package:learnflex/features/subtitles/data/transcription_api_repository.dart';
import 'package:learnflex/features/subtitles/domain/repositories/subtitle_repository.dart';
import 'package:learnflex/features/subtitles/domain/repositories/transcription_repository.dart';
import 'package:learnflex/features/subtitles/domain/usecases/pick_default_source.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_cubit.dart';

/// Registers what the subtitles feature reads and writes. The cubit is
/// registered here and made at the tree edge, by whoever puts it above the
/// screen — a cubit belongs to a visit, not to the container.
void registerSubtitlesFeature(GetIt sl) {
  sl
    ..registerLazySingleton<SubtitlesApiRepository>(
      () => SubtitlesApiRepository(sl<SidecarClient>()),
    )
    ..registerLazySingleton<SubtitleRepository>(
      () => sl<SubtitlesApiRepository>(),
    )
    ..registerLazySingleton<SubtitleFilePicker>(
      () => const SubtitleFilePickerImpl(),
    )
    ..registerLazySingleton<TranscriptionRepository>(
      () => TranscriptionApiRepository(sl<SidecarClient>()),
    )
    ..registerLazySingleton<PickDefaultSource>(() => const PickDefaultSource())
    ..registerFactory(
      () => SubtitlesCubit(
        sl<SubtitleRepository>(),
        sl<SubtitleFilePicker>(),
        sl<PickDefaultSource>(),
      ),
    );
}
