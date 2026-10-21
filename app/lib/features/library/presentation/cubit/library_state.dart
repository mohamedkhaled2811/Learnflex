import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/domain/entities/media_library.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';

/// The grid's filter tabs.
enum LibraryFilter { all, unwatched, inProgress }

/// The library: every video the added folders hold, how the grid is narrowed,
/// and the provider named in the header.
class LibraryState extends Equatable {
  const LibraryState({
    this.library,
    this.loading = true,
    this.error,
    this.filter = LibraryFilter.all,
    this.query = '',
    this.provider,
  });

  /// Null before the first load answers.
  final MediaLibrary? library;

  final bool loading;

  /// Why the last load failed.
  final String? error;

  final LibraryFilter filter;

  /// The search box's text; matches titles and file names.
  final String query;

  final ({ProviderPreset preset, bool remote})? provider;

  static bool matches(LibraryVideo v, LibraryFilter f) => switch (f) {
    LibraryFilter.all => true,
    LibraryFilter.unwatched => v.status == VideoStatus.unwatched,
    LibraryFilter.inProgress => v.status == VideoStatus.inProgress,
  };

  /// How many of the library's videos each tab holds.
  int count(LibraryFilter f) =>
      library?.videos.where((v) => matches(v, f)).length ?? 0;

  /// The videos the grid shows.
  List<LibraryVideo> get shown {
    final q = query.toLowerCase();
    return [
      for (final v in library?.videos ?? const <LibraryVideo>[])
        if (matches(v, filter) &&
            (q.isEmpty ||
                v.title.toLowerCase().contains(q) ||
                v.file.toLowerCase().contains(q)))
          v,
    ];
  }

  LibraryState copyWith({
    MediaLibrary? library,
    bool? loading,
    Object? error = unset,
    LibraryFilter? filter,
    String? query,
    ({ProviderPreset preset, bool remote})? provider,
  }) => LibraryState(
    library: library ?? this.library,
    loading: loading ?? this.loading,
    error: identical(error, unset) ? this.error : error as String?,
    filter: filter ?? this.filter,
    query: query ?? this.query,
    provider: provider ?? this.provider,
  );

  @override
  List<Object?> get props => [library, loading, error, filter, query, provider];
}
