import 'package:get_it/get_it.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/subtitles/data/subtitle_file_picker.dart';
import 'package:learnflex/features/subtitles/data/subtitles_api_repository.dart';
import 'package:learnflex/features/subtitles/domain/repositories/subtitle_repository.dart';

/// Registers what the subtitles feature reads and writes. The cubit is not here:
/// a cubit is made at the tree edge, by whoever puts it above the screen.
void registerSubtitlesFeature(GetIt sl) {
  sl
    ..registerLazySingleton<SubtitlesApiRepository>(
      () => SubtitlesApiRepository(sl<SidecarClient>()),
    )
    ..registerLazySingleton<SubtitleRepository>(() => sl<SubtitlesApiRepository>())
    ..registerLazySingleton<SubtitleFilePicker>(() => const SubtitleFilePickerImpl());
}
