import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/vocabulary/domain/entities/film.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';
import 'package:learnflex/features/vocabulary/domain/vocabulary_filter.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';

/// The active learner's saved words.
abstract interface class VocabularyRepository {
  /// One page of the list and how many entries [filter] matches in all.
  Future<Result<({List<VocabEntry> entries, int total})>> search(
    VocabularyFilter filter, {
    required int limit,
    required int offset,
  });

  /// The films the learner has words from, with their counts.
  Future<Result<List<Film>>> films();

  /// Saves [card] and the line it came from, marking the word learning; answers
  /// the saved entry. The sidecar copies the card, so it is sent as it was
  /// answered rather than rebuilt from the parts the vocabulary keeps.
  Future<Result<VocabEntry>> saveCard({
    required int sourceId,
    required int cueIndex,
    required WordCard card,
  });

  /// Sets one word's status, by lemma, for the active learner.
  Future<Result<Unit>> setStatus({
    required String lemma,
    required String status,
  });

  /// Replaces an entry's note and answers the stored entry.
  Future<Result<VocabEntry>> saveNotes(int id, String notes);

  Future<Result<Unit>> delete(int id);

  /// Writes a CSV file or a folder of Obsidian notes; answers how many words
  /// went in.
  Future<Result<int>> export({
    required String format,
    required String path,
    String? mediaId,
  });
}
