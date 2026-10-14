import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/di/injection.dart';
import 'package:learnflex/features/vocabulary/presentation/cubit/vocabulary_cubit.dart';
import 'package:learnflex/features/vocabulary/presentation/vocabulary_screen.dart';

/// The vocabulary screen, with a cubit that lasts no longer than the visit.
Route<void> vocabularyRoute() => MaterialPageRoute<void>(
  builder: (_) => BlocProvider(
    create: (_) => sl<VocabularyCubit>()..load(),
    child: const VocabularyScreen(),
  ),
);
