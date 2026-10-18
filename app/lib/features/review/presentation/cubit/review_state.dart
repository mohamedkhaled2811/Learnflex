import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';

/// A review session: the words it holds, film by film in the order each film
/// says them, which are graded, the one being reviewed, and whether its answer
/// is up.
class ReviewState extends Equatable {
  const ReviewState({
    this.film,
    this.entries = const [],
    this.graded = const {},
    this.position = 0,
    this.done = 0,
    this.known = 0,
    this.relearning = 0,
    this.loading = true,
    this.revealed = false,
    this.grading = false,
    this.preview = const {},
    this.error,
  });

  /// The film being reviewed on its own, or null when the session is
  /// everything due.
  final String? film;

  /// The session's words. Each film's words sit together.
  final List<VocabEntry> entries;

  /// The rating each graded word got, by entry id.
  final Map<int, String> graded;

  /// Index in [entries] of the word being reviewed.
  final int position;

  /// How many words the learner has graded in this session, across reloads.
  final int done;

  /// How many of those graded words are known now.
  final int known;

  /// How many were graded Again and went back to learning.
  final int relearning;

  final bool loading;

  /// The answer is showing.
  final bool revealed;

  /// A grade is in flight; the buttons are disabled.
  final bool grading;

  /// Seconds until due, per grade. Empty until the answer is showing.
  final Map<String, int> preview;

  /// Why the words could not be loaded.
  final String? error;

  /// The word being reviewed, or null when every word is graded.
  VocabEntry? get current {
    if (position < 0 || position >= entries.length) return null;
    final entry = entries[position];
    return graded.containsKey(entry.id) ? null : entry;
  }

  /// The indices in [entries] of the film [index] is in, first to last.
  ({int start, int end}) filmAt(int index) {
    final media = entries[index].mediaId;
    var start = index, end = index;
    while (start > 0 && entries[start - 1].mediaId == media) {
      start--;
    }
    while (end < entries.length - 1 && entries[end + 1].mediaId == media) {
      end++;
    }
    return (start: start, end: end);
  }

  /// The first word not yet graded at or after [from], wrapping around to the
  /// start; null when every word is graded.
  int? nextUngraded(int from) {
    for (var i = 0; i < entries.length; i++) {
      final at = (from + i) % entries.length;
      if (!graded.containsKey(entries[at].id)) return at;
    }
    return null;
  }

  /// The first word not yet graded in the nearest film before ([step] -1) or
  /// after ([step] 1) the current one; null when there is none that way.
  int? filmStep(int step) {
    if (entries.isEmpty) return null;
    final here = filmAt(position);
    var i = step < 0 ? here.start - 1 : here.end + 1;
    while (i >= 0 && i < entries.length) {
      final there = filmAt(i);
      for (var at = there.start; at <= there.end; at++) {
        if (!graded.containsKey(entries[at].id)) return at;
      }
      i = step < 0 ? there.start - 1 : there.end + 1;
    }
    return null;
  }

  ReviewState copyWith({
    Object? film = unset,
    List<VocabEntry>? entries,
    Map<int, String>? graded,
    int? position,
    int? done,
    int? known,
    int? relearning,
    bool? loading,
    bool? revealed,
    bool? grading,
    Map<String, int>? preview,
    Object? error = unset,
  }) => ReviewState(
    film: identical(film, unset) ? this.film : film as String?,
    entries: entries ?? this.entries,
    graded: graded ?? this.graded,
    position: position ?? this.position,
    done: done ?? this.done,
    known: known ?? this.known,
    relearning: relearning ?? this.relearning,
    loading: loading ?? this.loading,
    revealed: revealed ?? this.revealed,
    grading: grading ?? this.grading,
    preview: preview ?? this.preview,
    error: identical(error, unset) ? this.error : error as String?,
  );

  @override
  List<Object?> get props => [
    film,
    entries,
    graded,
    position,
    done,
    known,
    relearning,
    loading,
    revealed,
    grading,
    preview,
    error,
  ];
}
