import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/error/failure_mapper.dart';
import 'package:learnflex/features/review/domain/repositories/review_repository.dart';
import 'package:learnflex/features/review/presentation/cubit/review_state.dart';

/// One due word at a time: the queue, the answer, and the grade that schedules
/// the next time the word comes back.
class ReviewCubit extends Cubit<ReviewState> {
  ReviewCubit(this._review) : super(const ReviewState());

  /// How many due words to ask for at a time.
  static const pageSize = 50;

  final ReviewRepository _review;

  /// Fetches what is due now.
  Future<void> load() async {
    emit(state.copyWith(loading: true, error: null));
    try {
      final page = await _review.due(limit: pageSize);
      if (isClosed) return;
      emit(state.copyWith(entries: page.entries, loading: false));
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(loading: false, error: messageFor(error)));
    }
  }

  /// Shows the answer and fetches the intervals of its grades.
  Future<void> reveal() async {
    final entry = state.current;
    if (entry == null || state.revealed) return;
    emit(state.copyWith(revealed: true, preview: const {}));
    try {
      final preview = await _review.preview(entry.id);
      if (isClosed || state.current?.id != entry.id) return;
      emit(state.copyWith(preview: preview));
    } catch (_) {
      // The intervals are optional.
    }
  }

  /// Saves a grade and moves on to the next word. Null when it worked, else the
  /// message to show.
  Future<String?> grade(String rating) async {
    final entry = state.current;
    if (entry == null || !state.revealed || state.grading) return null;
    emit(state.copyWith(grading: true));
    try {
      await _review.grade(entry.id, rating);
      if (isClosed) return null;
      final rest = state.entries.skip(1).toList();
      emit(
        state.copyWith(
          entries: rest,
          done: state.done + 1,
          revealed: false,
          preview: const {},
          grading: false,
        ),
      );
      if (rest.isEmpty) await load();
      return null;
    } catch (error) {
      if (isClosed) return null;
      emit(state.copyWith(grading: false));
      return messageFor(error);
    }
  }
}
