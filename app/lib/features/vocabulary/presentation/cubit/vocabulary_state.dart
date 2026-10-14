import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';
import 'package:learnflex/features/vocabulary/domain/entities/film.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';
import 'package:learnflex/features/vocabulary/domain/vocabulary_filter.dart';

/// The vocabulary list: what it shows, what has been loaded, and the film and due
/// counts.
class VocabularyState extends Equatable {
  const VocabularyState({
    this.filter = const VocabularyFilter(),
    this.entries = const [],
    this.total = 0,
    this.loading = false,
    this.error,
    this.films = const [],
    this.dueCount = 0,
  });

  final VocabularyFilter filter;

  /// The pages loaded so far, in the filter's order.
  final List<VocabEntry> entries;

  /// How many entries the filter matches in all, loaded or not.
  final int total;

  final bool loading;

  /// Why the list could not be loaded.
  final String? error;

  final List<Film> films;

  /// Words due for review now.
  final int dueCount;

  VocabularyState copyWith({
    VocabularyFilter? filter,
    List<VocabEntry>? entries,
    int? total,
    bool? loading,
    Object? error = unset,
    List<Film>? films,
    int? dueCount,
  }) => VocabularyState(
    filter: filter ?? this.filter,
    entries: entries ?? this.entries,
    total: total ?? this.total,
    loading: loading ?? this.loading,
    error: identical(error, unset) ? this.error : error as String?,
    films: films ?? this.films,
    dueCount: dueCount ?? this.dueCount,
  );

  @override
  List<Object?> get props => [
    filter,
    entries,
    total,
    loading,
    error,
    films,
    dueCount,
  ];
}
