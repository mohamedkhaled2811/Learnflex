import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';
import 'package:learnflex/features/settings/domain/entities/media_folder.dart';

/// The folders the library reads videos from, and what the section is doing
/// with them.
class MediaFoldersState extends Equatable {
  const MediaFoldersState({
    this.folders = const [],
    this.loading = true,
    this.busy = false,
    this.error,
  });

  final List<MediaFolder> folders;

  /// Whether the folders are being read for the first time.
  final bool loading;

  /// Whether a folder is being added or removed.
  final bool busy;

  /// Why the last read, add or remove failed; cleared by one that worked.
  final String? error;

  MediaFoldersState copyWith({
    List<MediaFolder>? folders,
    bool? loading,
    bool? busy,
    Object? error = unset,
  }) => MediaFoldersState(
    folders: folders ?? this.folders,
    loading: loading ?? this.loading,
    busy: busy ?? this.busy,
    error: identical(error, unset) ? this.error : error as String?,
  );

  @override
  List<Object?> get props => [folders, loading, busy, error];
}
