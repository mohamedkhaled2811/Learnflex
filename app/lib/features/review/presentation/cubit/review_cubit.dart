import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/state/app_cubit.dart';
import 'package:learnflex/features/review/domain/repositories/review_repository.dart';
import 'package:learnflex/features/review/presentation/cubit/review_state.dart';

/// A review session, of everything due or of one film: the words, the one
/// being reviewed, its answer, and the grade that schedules when it comes back.
class ReviewCubit extends AppCubit<ReviewState> {
  ReviewCubit(this._review) : super(const ReviewState());

  /// How many due words to ask for at a time: the sidecar's most, so a film's
  /// due words are rarely split between two loads.
  // ponytail: one page; page by film if a learner ever has more due at once
  static const pageSize = 200;

  /// How many of one film's words to ask for: the sidecar's most.
  static const filmPageSize = 500;

  final ReviewRepository _review;

  /// Fetches the words of [film], or everything due when it is null.
  Future<void> load({String? film}) async {
    emit(state.copyWith(film: film, loading: true, error: null));
    final result = film == null
        ? await _review.due(limit: pageSize)
        : await _review.film(film, limit: filmPageSize);
    if (isClosed) return;
    result.fold(
      (failure) => emit(state.copyWith(loading: false, error: failure.message)),
      (page) => emit(
        state.copyWith(
          entries: page.entries,
          graded: const {},
          position: 0,
          loading: false,
          revealed: false,
          preview: const {},
        ),
      ),
    );
  }

  /// Makes the word at [index] the one being reviewed. A graded word stays
  /// graded, so it is not picked.
  void select(int index) {
    if (index < 0 || index >= state.entries.length) return;
    if (index == state.position || state.grading) return;
    if (state.graded.containsKey(state.entries[index].id)) return;
    emit(state.copyWith(position: index, revealed: false, preview: const {}));
  }

  /// Moves to the nearest film before ([step] -1) or after ([step] 1) that
  /// still has a word to grade.
  void stepFilm(int step) {
    final to = state.filmStep(step);
    if (to != null) select(to);
  }

  /// Shows the answer and fetches the intervals of its grades. The intervals
  /// are optional: one that fails just leaves them out.
  Future<void> reveal() async {
    final entry = state.current;
    if (entry == null || state.revealed) return;
    emit(state.copyWith(revealed: true, preview: const {}));
    final result = await _review.preview(entry.id);
    if (isClosed || state.current?.id != entry.id) return;
    if (result case Right(value: final preview)) {
      emit(state.copyWith(preview: preview));
    }
  }

  /// Saves a grade and moves on to the next word not yet graded. Null when it
  /// worked, else the message to show. Once everything due is graded it asks
  /// what is due again; a film's session just ends.
  Future<String?> grade(String rating) async {
    final entry = state.current;
    if (entry == null || !state.revealed || state.grading) return null;
    emit(state.copyWith(grading: true));
    final result = await _review.grade(entry.id, rating);
    if (isClosed) return null;
    switch (result) {
      case Left(value: final failure):
        emit(state.copyWith(grading: false));
        return failure.message;
      case Right(value: final status):
        final graded = {...state.graded, entry.id: rating};
        final next = state
            .copyWith(graded: graded)
            .nextUngraded(state.position + 1);
        emit(
          state.copyWith(
            graded: graded,
            position: next ?? state.position,
            done: state.done + 1,
            known: state.known + (status == 'known' ? 1 : 0),
            relearning: state.relearning + (rating == 'again' ? 1 : 0),
            revealed: false,
            preview: const {},
            grading: false,
          ),
        );
        if (next == null && state.film == null) await load();
        return null;
    }
  }
}
