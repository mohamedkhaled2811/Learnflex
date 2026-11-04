import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/domain/entities/media_library.dart';
import 'package:learnflex/features/library/domain/entities/video_folder.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';

/// The grid's filter tabs.
enum LibraryFilter { all, unwatched, inProgress }

/// The library: every video the added folders hold, the folder being browsed,
/// how the grid is narrowed, and the provider named in the header.
class LibraryState extends Equatable {
  const LibraryState({
    this.library,
    this.loading = true,
    this.error,
    this.filter = LibraryFilter.all,
    this.query = '',
    this.trail = const [],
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

  /// The path of each folder opened from the library's root down to the one
  /// being browsed; empty at the root.
  final List<String> trail;

  final ({ProviderPreset preset, bool remote})? provider;

  /// The folders [trail] opens, from the root down; it stops at a folder the
  /// library no longer shows.
  List<VideoFolder> get opened {
    final folders = <VideoFolder>[];
    var at = library?.shelf;
    for (final path in trail) {
      at = at?.folderAt(path);
      if (at == null) break;
      folders.add(at);
    }
    return folders;
  }

  /// The folder the grid browses: the last one opened, else the root.
  VideoFolder get folder {
    final opened = this.opened;
    return opened.isEmpty
        ? library?.shelf ?? const VideoFolder(path: '')
        : opened.last;
  }

  static bool matches(LibraryVideo v, LibraryFilter f) => switch (f) {
    LibraryFilter.all => true,
    LibraryFilter.unwatched => v.status == VideoStatus.unwatched,
    LibraryFilter.inProgress => v.status == VideoStatus.inProgress,
  };

  /// How many of the browsed folder's videos each tab holds, its subfolders
  /// included.
  int count(LibraryFilter f) =>
      folder.videos.where((v) => matches(v, f)).length;

  /// The cards the grid shows: the browsed folder's entries the filter keeps,
  /// a folder kept while any of its videos is. A search instead lists every
  /// video in the library whose title or file matches, wherever it sits.
  List<LibraryEntry> get shown {
    final q = query.toLowerCase();
    if (q.isNotEmpty) {
      return [
        for (final v in library?.videos ?? const <LibraryVideo>[])
          if (matches(v, filter) &&
              (v.title.toLowerCase().contains(q) ||
                  v.file.toLowerCase().contains(q)))
            VideoEntry(v),
      ];
    }
    return [
      for (final e in folder.entries)
        if (e.videos.any((v) => matches(v, filter))) e,
    ];
  }

  LibraryState copyWith({
    MediaLibrary? library,
    bool? loading,
    Object? error = unset,
    LibraryFilter? filter,
    String? query,
    List<String>? trail,
    ({ProviderPreset preset, bool remote})? provider,
  }) => LibraryState(
    library: library ?? this.library,
    loading: loading ?? this.loading,
    error: identical(error, unset) ? this.error : error as String?,
    filter: filter ?? this.filter,
    query: query ?? this.query,
    trail: trail ?? this.trail,
    provider: provider ?? this.provider,
  );

  @override
  List<Object?> get props => [
    library,
    loading,
    error,
    filter,
    query,
    trail,
    provider,
  ];
}
