import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/di/injection.dart';
import 'package:learnflex/features/review/presentation/cubit/review_cubit.dart';
import 'package:learnflex/features/review/presentation/review_screen.dart';

/// The review screen, with a cubit that lasts no longer than the session.
Route<void> reviewRoute({required bool nativeRtl}) => MaterialPageRoute<void>(
  builder: (_) => BlocProvider(
    create: (_) => sl<ReviewCubit>()..load(),
    child: ReviewScreen(nativeRtl: nativeRtl),
  ),
);
