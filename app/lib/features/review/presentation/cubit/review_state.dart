import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';

/// A review session: what is still due, how far the learner has come, and
/// whether the answer is up.
class ReviewState extends Equatable {
  const ReviewState({
    this.entries = const [],
    this.done = 0,
    this.loading = true,
    this.revealed = false,
    this.grading = false,
    this.preview = const {},
    this.error,
  });

  /// Still to review, in the order they came back in.
  final List<VocabEntry> entries;

  /// How many words the learner has graded in this session.
  final int done;

  final bool loading;

  /// The answer is showing.
  final bool revealed;

  /// A grade is in flight; the buttons are disabled.
  final bool grading;

  /// Seconds until due, per grade. Empty until the answer is showing.
  final Map<String, int> preview;

  /// Why the queue could not be loaded.
  final String? error;

  /// The word being reviewed, or null when nothing is due.
  VocabEntry? get current => entries.isEmpty ? null : entries.first;

  ReviewState copyWith({
    List<VocabEntry>? entries,
    int? done,
    bool? loading,
    bool? revealed,
    bool? grading,
    Map<String, int>? preview,
    Object? error = unset,
  }) => ReviewState(
    entries: entries ?? this.entries,
    done: done ?? this.done,
    loading: loading ?? this.loading,
    revealed: revealed ?? this.revealed,
    grading: grading ?? this.grading,
    preview: preview ?? this.preview,
    error: identical(error, unset) ? this.error : error as String?,
  );

  @override
  List<Object?> get props => [
    entries,
    done,
    loading,
    revealed,
    grading,
    preview,
    error,
  ];
}
