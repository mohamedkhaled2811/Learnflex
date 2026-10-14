import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/di/injection.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/review/presentation/cubit/review_cubit.dart';
import 'package:learnflex/features/review/presentation/review_screen.dart';
import 'package:learnflex/features/vocabulary/domain/repositories/vocabulary_repository.dart';
import 'package:learnflex/features/vocabulary/presentation/cubit/vocabulary_cubit.dart';
import 'package:learnflex/features/vocabulary/presentation/vocabulary_screen.dart';
import 'package:learnflex/main.dart';

/// The app's destinations by name. The library is the home screen, not a
/// route, so only the screens it opens are named.
abstract final class Routes {
  static const player = '/player';
  static const vocabulary = '/vocabulary';
  static const review = '/review';
}

/// What the player route is asked to play: the file; `resume` true to go on
/// from the saved position, false to start over, null to ask; `prewatch` false
/// to skip the pre-watch screen and play at once.
typedef PlayerRequest = ({String path, bool? resume, bool prewatch});

/// Builds the screen a named route asks for, with the cubit that lasts no
/// longer than the visit.
abstract final class RouteGenerator {
  /// The generator [MaterialApp] is given. The player route takes a
  /// [PlayerRequest]; the review route takes whether the learner's language is
  /// written right to left.
  static Route<void> onGenerateRoute(RouteSettings settings) =>
      switch (settings.name) {
        Routes.player => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) {
            final request = settings.arguments as PlayerRequest;
            return PlayerScreen(
              sidecar: sl<SidecarClient>(),
              vocabulary: sl<VocabularyRepository>(),
              initialPath: request.path,
              resume: request.resume,
              prewatch: request.prewatch,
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
          builder: (_) => BlocProvider(
            create: (_) => sl<ReviewCubit>()..load(),
            child: ReviewScreen(
              nativeRtl: settings.arguments as bool? ?? false,
            ),
          ),
        ),
        _ => throw FlutterError('No route named ${settings.name}'),
      };
}
