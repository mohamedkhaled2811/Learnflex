import 'package:learnflex/features/vocabulary/data/vocabulary_dto.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';

/// The review queue's wire shapes: `GET /review/due`,
/// `GET /review/media/{id}` and `GET /review/{id}/preview`.

/// `GET /review/due`: what is due now, and how much is due in all.
///
/// The count is not the length of the page — the sidecar answers with the whole
/// queue and the app asks for a slice — so it is kept beside the entries rather
/// than derived from them.
class DueReviewsDto {
  const DueReviewsDto({required this.count, this.entries = const []});

  factory DueReviewsDto.fromJson(Map<String, dynamic> json) => DueReviewsDto(
    count: json['due_count'] as int,
    entries: [
      for (final entry in json['entries'] as List)
        VocabEntryDto.fromJson(entry as Map<String, dynamic>).toDomain(),
    ],
  );

  final int count;
  final List<VocabEntry> entries;
}

/// `GET /review/media/{id}`: one film's words still being learned, and how many
/// there are in all.
class FilmReviewsDto {
  const FilmReviewsDto({required this.count, this.entries = const []});

  factory FilmReviewsDto.fromJson(Map<String, dynamic> json) => FilmReviewsDto(
    count: json['total'] as int,
    entries: [
      for (final entry in json['entries'] as List)
        VocabEntryDto.fromJson(entry as Map<String, dynamic>).toDomain(),
    ],
  );

  final int count;
  final List<VocabEntry> entries;
}

/// `GET /review/{id}/preview`: when the card would come back for each grade.
///
/// Four keys, one per grade the sidecar rates with, and the value is seconds
/// until due — which is what `review_intervals.dart` turns into "3 days".
///
/// This reads its keys as counts or it fails. The version before it kept only
/// the values that happened to be integers and dropped the rest, so a rating the
/// sidecar answered with something else for was drawn with the keyboard shortcut
/// instead of an interval — the learner is told a card is due in four weeks and
/// sees nothing at all.
class ReviewPreviewDto {
  const ReviewPreviewDto({this.intervals = const {}});

  factory ReviewPreviewDto.fromJson(Map<String, dynamic> json) =>
      ReviewPreviewDto(
        intervals: {
          for (final MapEntry(:key, :value) in json.entries)
            key: value as int,
        },
      );

  /// Seconds until due, by rating: again, hard, good, easy.
  final Map<String, int> intervals;

  /// How long until [rating] would bring the card back, or null when the
  /// sidecar did not answer for it.
  int? secondsUntilDue(String rating) => intervals[rating];
}