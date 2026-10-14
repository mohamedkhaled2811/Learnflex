import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/di/injection.dart';
import 'package:learnflex/features/review/presentation/cubit/review_cubit.dart';
import 'package:learnflex/features/review/presentation/review_screen.dart';
import 'package:learnflex/features/vocabulary/presentation/cubit/vocabulary_cubit.dart';
import 'package:learnflex/features/vocabulary/presentation/vocabulary_screen.dart';

/// The app's destinations by name. The player itself is the home screen, not a
/// route, so only the screens the player opens are named.
abstract final class Routes {
  static const vocabulary = '/vocabulary';
  static const review = '/review';
}

/// Builds the screen a named route asks for, with the cubit that lasts no
/// longer than the visit.
abstract final class RouteGenerator {
  /// The generator [MaterialApp] is given. The review route takes one argument:
  /// whether the learner's language is written right to left.
  static Route<void> onGenerateRoute(RouteSettings settings) =>
      switch (settings.name) {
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
