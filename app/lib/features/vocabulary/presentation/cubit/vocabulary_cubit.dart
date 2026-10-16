import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/review/domain/repositories/review_repository.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';
import 'package:learnflex/features/vocabulary/domain/repositories/vocabulary_repository.dart';
import 'package:learnflex/features/vocabulary/domain/vocabulary_filter.dart';
import 'package:learnflex/features/vocabulary/presentation/cubit/vocabulary_state.dart';

/// The vocabulary list: filtering it, paging through it, and the things the
/// learner does to one saved word.
class VocabularyCubit extends Cubit<VocabularyState> {
  VocabularyCubit(this._vocabulary, this._review)
    : super(const VocabularyState());

  /// How many entries a page holds.
  static const pageSize = 50;

  final VocabularyRepository _vocabulary;
  final ReviewRepository _review;

  /// The number of the newest list request; answers to older ones are dropped.
  int _request = 0;

  /// The first load: the list, the films and the due count.
  Future<void> load() => Future.wait([refresh(), loadSummary()]);

  /// Loads the first page of the current filter's list.
  Future<void> refresh() => _load(reset: true);

  /// Appends the next page, when there is one and nothing is loading.
  Future<void> loadMore() async {
    if (!state.loading && state.entries.length < state.total) {
      await _load(reset: false);
    }
  }

  /// Changes what the list shows and loads its first page.
  Future<void> filterBy(VocabularyFilter Function(VocabularyFilter) change) {
    emit(state.copyWith(filter: change(state.filter)));
    return refresh();
  }

  Future<void> _load({required bool reset}) async {
    final request = ++_request;
    final filter = state.filter;
    final offset = reset ? 0 : state.entries.length;
    emit(state.copyWith(loading: true, error: null));
    final result = await _vocabulary.search(
      filter,
      limit: pageSize,
      offset: offset,
    );
    if (isClosed || request != _request) return;
    result.fold(
      (failure) => emit(state.copyWith(loading: false, error: failure.message)),
      (page) => emit(
        state.copyWith(
          entries: reset ? page.entries : [...state.entries, ...page.entries],
          total: page.total,
          loading: false,
        ),
      ),
    );
  }

  /// Loads the films the learner has words from, and the number due for review.
  /// Both decorate the list, so one that fails leaves the number it would have
  /// set alone rather than showing.
  Future<void> loadSummary() async {
    final films = await _vocabulary.films();
    final due = await _review.due(limit: 1);
    if (isClosed) return;
    emit(
      state.copyWith(
        films: films.fold(
          (failure) {
            debugPrint('vocabulary summary: $failure');
            return state.films;
          },
          (films) => films,
        ),
        dueCount: due.fold(
          (failure) {
            debugPrint('vocabulary summary: $failure');
            return state.dueCount;
          },
          (due) => due.count,
        ),
      ),
    );
  }

  /// Gives the entry [status], showing it at once and going back if the call
  /// fails. Null when it worked, else the message to show.
  Future<String?> setStatus(VocabEntry entry, String status) async {
    final before = entry.status;
    _replace(entry.copyWith(status: status));
    final result = await _vocabulary.setStatus(
      lemma: entry.lemma,
      status: status,
    );
    return result.fold(
      (failure) {
        _replace(entry.copyWith(status: before));
        return failure.message;
      },
      (_) => null,
    );
  }

  /// Saves a note on the entry. Null when it worked, else the message to show.
  Future<String?> saveNotes(VocabEntry entry, String notes) async {
    final result = await _vocabulary.saveNotes(entry.id, notes);
    return result.fold(
      (failure) => failure.message,
      (saved) {
        _replace(saved);
        return null;
      },
    );
  }

  /// Takes the entry out of the list, leaving [state.total] one lower. Returns
  /// where it was, for [unhide].
  int hide(VocabEntry entry) {
    final at = state.entries.indexOf(entry);
    if (at < 0 || isClosed) return at;
    emit(
      state.copyWith(
        entries: [...state.entries]..removeAt(at),
        total: state.total - 1,
      ),
    );
    return at;
  }

  /// Puts a hidden entry back at [at]: the undo of [hide].
  void unhide(VocabEntry entry, int at) {
    if (isClosed) return;
    emit(
      state.copyWith(
        entries: [...state.entries]
          ..insert(at.clamp(0, state.entries.length), entry),
        total: state.total + 1,
      ),
    );
  }

  /// Deletes the entry and refreshes the counts. Null when it worked, else the
  /// message to show.
  Future<String?> deleteForGood(VocabEntry entry) async {
    final result = await _vocabulary.delete(entry.id);
    if (result case Left(value: final failure)) return failure.message;
    await loadSummary();
    return null;
  }

  /// Exports the list to [path]: `written` words went in, or `error` says why
  /// not.
  Future<({int written, String? error})> export({
    required String format,
    required String path,
    String? mediaId,
  }) async {
    final result = await _vocabulary.export(
      format: format,
      path: path,
      mediaId: mediaId,
    );
    return result.fold(
      (failure) => (written: 0, error: failure.message),
      (written) => (written: written, error: null),
    );
  }

  /// Replaces one entry in the list, keeping its place.
  void _replace(VocabEntry entry) {
    if (isClosed) return;
    emit(
      state.copyWith(
        entries: [for (final e in state.entries) e.id == entry.id ? entry : e],
      ),
    );
  }
}
