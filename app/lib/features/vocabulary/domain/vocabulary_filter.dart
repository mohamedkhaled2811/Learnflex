import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';

/// The orders the list can be in; the values are the `sort` names the API takes.
abstract final class VocabularySort {
  static const newest = 'newest';
  static const oldest = 'oldest';
  static const az = 'az';
  static const due = 'due';
}

/// What the list is showing: the search text, the filters and the order.
class VocabularyFilter extends Equatable {
  const VocabularyFilter({
    this.query = '',
    this.status,
    this.kind,
    this.mediaId,
    this.sinceDays,
    this.sort = VocabularySort.newest,
  });

  final String query;

  /// unknown | learning | known; null is "any".
  final String? status;

  final String? kind;

  /// A film's media id; null is every film.
  final String? mediaId;

  /// Saved within this many days; null is any time.
  final int? sinceDays;

  final String sort;

  /// A field left out keeps its value; the four nullable filters can also be
  /// cleared by passing null.
  VocabularyFilter copyWith({
    String? query,
    Object? status = unset,
    Object? kind = unset,
    Object? mediaId = unset,
    Object? sinceDays = unset,
    String? sort,
  }) => VocabularyFilter(
    query: query ?? this.query,
    status: identical(status, unset) ? this.status : status as String?,
    kind: identical(kind, unset) ? this.kind : kind as String?,
    mediaId: identical(mediaId, unset) ? this.mediaId : mediaId as String?,
    sinceDays: identical(sinceDays, unset) ? this.sinceDays : sinceDays as int?,
    sort: sort ?? this.sort,
  );

  @override
  List<Object?> get props => [query, status, kind, mediaId, sinceDays, sort];
}
