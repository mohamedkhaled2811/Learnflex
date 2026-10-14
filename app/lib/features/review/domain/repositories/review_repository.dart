import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';

/// The review queue: what is due now, the intervals a grade would give, and the
/// grades themselves. The FSRS scheduler that decides all of it lives in the
/// sidecar.
abstract interface class ReviewRepository {
  /// What is due now, the longest overdue first, and how many are due in all.
  Future<({int count, List<VocabEntry> entries})> due({required int limit});

  /// Seconds until due for each grade: 'again', 'hard', 'good', 'easy'.
  Future<Map<String, int>> preview(int entryId);

  /// Saves the grade for one entry; [rating] is one of 'again', 'hard', 'good',
  /// 'easy'.
  Future<void> grade(int entryId, String rating);
}
