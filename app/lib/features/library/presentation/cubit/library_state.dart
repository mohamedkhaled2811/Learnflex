import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';
import 'package:learnflex/features/library/domain/entities/library_folder.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';

/// The grid's filter tabs.
enum LibraryFilter { all, unwatched, inProgress }

/// The library: the folder shown, how its grid is narrowed, and the provider
/// named in the header.
class LibraryState extends Equatable {
  const LibraryState({
    this.folder,
    this.loading = true,
    this.error,
    this.filter = LibraryFilter.all,
    this.query = '',
    this.provider,
  });

  /// Null before the first load answers, or when no folder was ever chosen.
  final LibraryFolder? folder;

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

  /// How many of the folder's videos each tab holds.
  int count(LibraryFilter f) =>
      folder?.videos.where((v) => matches(v, f)).length ?? 0;

  /// The videos the grid shows.
  List<LibraryVideo> get shown {
    final q = query.toLowerCase();
    return [
      for (final v in folder?.videos ?? const <LibraryVideo>[])
        if (matches(v, filter) &&
            (q.isEmpty ||
                v.title.toLowerCase().contains(q) ||
                v.file.toLowerCase().contains(q)))
          v,
    ];
  }

  LibraryState copyWith({
    Object? folder = unset,
    bool? loading,
    Object? error = unset,
    LibraryFilter? filter,
    String? query,
    ({ProviderPreset preset, bool remote})? provider,
  }) => LibraryState(
    folder: identical(folder, unset) ? this.folder : folder as LibraryFolder?,
    loading: loading ?? this.loading,
    error: identical(error, unset) ? this.error : error as String?,
    filter: filter ?? this.filter,
    query: query ?? this.query,
    provider: provider ?? this.provider,
  );

  @override
  List<Object?> get props => [folder, loading, error, filter, query, provider];
}
