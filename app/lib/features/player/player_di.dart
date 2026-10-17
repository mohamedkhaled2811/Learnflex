import 'package:get_it/get_it.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/player/data/media_api_repository.dart';
import 'package:learnflex/features/player/data/media_kit_video_player.dart';
import 'package:learnflex/features/player/data/player_preferences_api_repository.dart';
import 'package:learnflex/features/player/data/video_file_picker.dart';
import 'package:learnflex/features/player/domain/repositories/media_repository.dart';
import 'package:learnflex/features/player/domain/repositories/player_preferences_repository.dart';
import 'package:learnflex/features/player/domain/repositories/video_file_picker.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';
import 'package:learnflex/features/player/domain/usecases/replay_line.dart';
import 'package:learnflex/features/player/domain/usecases/save_position.dart';
import 'package:learnflex/features/player/domain/usecases/seek_by.dart';
import 'package:learnflex/features/player/presentation/cubit/controls_cubit.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_cubit.dart';

/// Registers what the player reads and writes.
///
/// The engine is one instance for the run, not one per visit: mpv is handed
/// file after file, and a second instance would be a second decoder behind
/// whichever film is playing.
void registerPlayerFeature(GetIt sl) {
  sl
    ..registerLazySingleton<MediaKitVideoPlayer>(MediaKitVideoPlayer.new)
    ..registerLazySingleton<VideoPlayerRepository>(
      () => sl<MediaKitVideoPlayer>(),
    )
    ..registerLazySingleton<MediaApiRepository>(
      () => MediaApiRepository(sl<SidecarClient>()),
    )
    ..registerLazySingleton<MediaRepository>(() => sl<MediaApiRepository>())
    ..registerLazySingleton<PlayerPreferencesRepository>(
      () => PlayerPreferencesApiRepository(sl<SidecarClient>()),
    )
    ..registerLazySingleton<VideoFilePicker>(() => const VideoFilePickerImpl())
    ..registerLazySingleton(() => SavePosition(sl<MediaRepository>()))
    // The two per-visit helpers: one holds a subscription while a slow replay
    // runs, so a visit gets its own rather than outliving the film.
    ..registerFactory(() => SeekBy(sl<VideoPlayerRepository>()))
    ..registerFactory(() => ReplayLine(sl<VideoPlayerRepository>()))
    // The two cubits belong to a visit, not to the container.
    ..registerFactory(
      () => PlaybackCubit(
        sl<VideoPlayerRepository>(),
        sl<MediaRepository>(),
        sl<PlayerPreferencesRepository>(),
        sl<SavePosition>(),
        sl<SeekBy>(),
        sl<ReplayLine>(),
      ),
    )
    ..registerFactory(() => ControlsCubit(sl<VideoPlayerRepository>()));
}
