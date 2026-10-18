import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/di/injection.dart';
import 'package:learnflex/core/routing/routes.dart';
import 'package:learnflex/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:learnflex/features/feed/presentation/cubit/feed_cubit.dart';
import 'package:learnflex/features/player/data/media_kit_video_player.dart';
import 'package:learnflex/features/player/domain/repositories/video_file_picker.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';
import 'package:learnflex/features/player/presentation/cubit/controls_cubit.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_cubit.dart';
import 'package:learnflex/features/player/presentation/player_screen.dart';
import 'package:learnflex/features/review/presentation/cubit/review_cubit.dart';
import 'package:learnflex/features/review/presentation/review_screen.dart';
import 'package:learnflex/features/subtitles/domain/repositories/transcription_repository.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_cubit.dart';
import 'package:learnflex/features/vocabulary/domain/repositories/vocabulary_repository.dart';
import 'package:learnflex/features/vocabulary/presentation/cubit/vocabulary_cubit.dart';
import 'package:learnflex/features/vocabulary/presentation/vocabulary_screen.dart';
import 'package:learnflex/features/word_cards/domain/repositories/deck_repository.dart';

/// Builds the screen a named route asks for, with the cubit that lasts no
/// longer than the visit.
///
/// The composition root for navigation: the one file that knows every screen a
/// route can reach, which is why it sits at `lib/` and not in `core/`. The
/// names it answers to are the shared vocabulary in `core/routing/routes.dart`.
abstract final class RouteGenerator {
  /// The generator [MaterialApp] is given. The player route takes a
  /// [PlayerRequest]; the review route takes a [ReviewRequest].
  static Route<void> onGenerateRoute(RouteSettings settings) =>
      switch (settings.name) {
        Routes.player => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) {
            final request = settings.arguments as PlayerRequest;
            return MultiBlocProvider(
              providers: [
                BlocProvider(create: (_) => sl<SubtitlesCubit>()),
                BlocProvider(create: (_) => sl<FeedCubit>()),
                BlocProvider(create: (_) => sl<ChatCubit>()),
                BlocProvider(create: (_) => sl<PlaybackCubit>()),
                BlocProvider(create: (_) => sl<ControlsCubit>()),
              ],
              child: PlayerScreen(
                request: request,
                player: sl<VideoPlayerRepository>(),
                surface: sl<MediaKitVideoPlayer>().surface,
                picker: sl<VideoFilePicker>(),
                vocabulary: sl<VocabularyRepository>(),
                decks: sl<DeckRepository>(),
                transcriptions: sl<TranscriptionRepository>(),
              ),
            );
          },
        ),
        Routes.vocabulary => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => BlocProvider(
            create: (_) => sl<VocabularyCubit>()..load(),
            child: const VocabularyScreen(),
          ),
        ),
        Routes.review => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) {
            final request =
                settings.arguments as ReviewRequest? ??
                (film: null, nativeRtl: false);
            return BlocProvider(
              create: (_) => sl<ReviewCubit>()..load(film: request.film),
              child: ReviewScreen(nativeRtl: request.nativeRtl),
            );
          },
        ),
        _ => throw FlutterError('No route named ${settings.name}'),
      };
}
