import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';

/// The review queue: what is due now, one film's words, the intervals a grade
/// would give, and the grades themselves. The FSRS scheduler that decides all
/// of it lives in the sidecar.
abstract interface class ReviewRepository {
  /// What is due now and how many are due in all. Each film's words come
  /// together, in the order the film says them; the film with the longest
  /// overdue word first.
  Future<Result<({int count, List<VocabEntry> entries})>> due({
    required int limit,
  });

  /// The words of one film still being learned, due or not, in the order the
  /// film says them, and how many there are in all.
  Future<Result<({int count, List<VocabEntry> entries})>> film(
    String mediaId, {
    required int limit,
  });

  /// Seconds until due for each grade: 'again', 'hard', 'good', 'easy'.
  Future<Result<Map<String, int>>> preview(int entryId);

  /// Saves the grade for one entry; [rating] is one of 'again', 'hard', 'good',
  /// 'easy'. Answers the word's status after it: unknown, learning or known.
  Future<Result<String>> grade(int entryId, String rating);
}
