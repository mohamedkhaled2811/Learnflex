import 'package:equatable/equatable.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/domain/entities/resume_point.dart';

/// A folder the library reads videos from, and how many it holds, its
/// subfolders included.
class LibraryFolder extends Equatable {
  const LibraryFolder({required this.path, required this.name, this.count = 0});

  final String path;

  /// The folder's own name, which is its last path segment.
  final String name;

  /// How many videos it holds, its subfolders included.
  final int count;

  @override
  List<Object?> get props => [path, name, count];
}

/// The home screen's library: every video under the folders the learner added,
/// those folders, and the video to resume.
class MediaLibrary extends Equatable {
  const MediaLibrary({
    this.folders = const [],
    this.videos = const [],
    this.resume,
  });

  /// The folders the library reads, in the order they were added.
  final List<LibraryFolder> folders;

  /// Every video those folders hold, in the order they are watched.
  final List<LibraryVideo> videos;

  /// The video in progress opened last; null when none is.
  final ResumePoint? resume;

  /// Whether the names are numbered episodes, so the section reads "Episodes".
  bool get isSeries =>
      videos.isNotEmpty && videos.every((v) => v.episode != null);

  /// The video [resume] points at.
  LibraryVideo? get resumeVideo {
    for (final v in videos) {
      if (v.path == resume?.path) return v;
    }
    return null;
  }

  /// The video the hero offers: the one in progress opened last, else the first
  /// one not watched yet, else the first there is.
  LibraryVideo? get featured {
    final resumed = resumeVideo;
    if (resumed != null) return resumed;
    for (final v in videos) {
      if (v.status != VideoStatus.watched) return v;
    }
    return videos.isEmpty ? null : videos.first;
  }

  /// The added folder whose files include [videoPath], for naming where a video
  /// came from; null for a video no folder claims.
  LibraryFolder? folderOf(String videoPath) {
    for (final folder in folders) {
      for (final separator in _separators) {
        if (videoPath.startsWith('${folder.path}$separator')) return folder;
      }
    }
    return null;
  }

  /// The separators a path can be written with: the sidecar and the app may
  /// name the same file differently.
  static const _separators = ['/', r'\'];

  @override
  List<Object?> get props => [folders, videos, resume];
}
