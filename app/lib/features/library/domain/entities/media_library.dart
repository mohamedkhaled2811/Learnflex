import 'package:equatable/equatable.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/domain/entities/resume_point.dart';
import 'package:learnflex/features/library/domain/entities/video_folder.dart';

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
    this.probing = false,
  });

  /// The folders the library reads, in the order they were added.
  final List<LibraryFolder> folders;

  /// Every video those folders hold, in the order they are watched.
  final List<LibraryVideo> videos;

  /// The video in progress opened last; null when none is.
  final ResumePoint? resume;

  /// The sidecar is still measuring videos it has not measured before —
  /// their durations, tracks and stills arrive with a later read.
  final bool probing;

  /// The library as the grid browses it: the videos straight inside an added
  /// folder, then every subfolder as a [VideoFolder], or as its video when it
  /// holds only one. Built once per library.
  VideoFolder get shelf => _shelves[this] ??= _shelf();

  static final _shelves = Expando<VideoFolder>();

  VideoFolder _shelf() {
    final top = _Dir(path: '', name: '');
    for (final v in videos) {
      var dir = top;
      final root = _rootOf(v.path);
      if (root != null) {
        var (_, start) = root;
        for (var i = start; i < v.path.length; i++) {
          if (!_separators.contains(v.path[i])) continue;
          dir = dir.dir(v.path.substring(0, i), v.path.substring(start, i));
          start = i + 1;
        }
      }
      dir.children.add(v);
    }
    return VideoFolder(path: '', entries: top.entries(), videos: videos);
  }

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
  LibraryFolder? folderOf(String videoPath) => _rootOf(videoPath)?.$1;

  /// The added folder whose files include [videoPath], and where the path
  /// under it starts; a folder already ending in a separator, such as `C:\`
  /// or `/`, is not given another.
  (LibraryFolder, int)? _rootOf(String videoPath) {
    for (final folder in folders) {
      final path = folder.path;
      final prefixes =
          path.isNotEmpty && _separators.contains(path[path.length - 1])
          ? [path]
          : [for (final separator in _separators) '$path$separator'];
      for (final prefix in prefixes) {
        if (videoPath.startsWith(prefix)) return (folder, prefix.length);
      }
    }
    return null;
  }

  /// The separators a path can be written with: the sidecar and the app may
  /// name the same file differently.
  static const _separators = ['/', r'\'];

  @override
  List<Object?> get props => [folders, videos, resume, probing];
}

/// A folder on disk while the shelf is built: its videos and subfolders, in
/// the order their first video is watched.
class _Dir {
  _Dir({required this.path, required this.name});

  final String path;
  final String name;

  /// Each a [LibraryVideo] or a [_Dir].
  final children = <Object>[];
  final _dirs = <String, _Dir>{};

  /// The subfolder at [path], made on first use.
  _Dir dir(String path, String name) => _dirs.putIfAbsent(path, () {
    final made = _Dir(path: path, name: name);
    children.add(made);
    return made;
  });

  List<LibraryVideo> get videos => [
    for (final c in children)
      if (c is _Dir) ...c.videos else c as LibraryVideo,
  ];

  List<LibraryEntry> entries() => [
    for (final c in children)
      if (c is _Dir) c.entry() else VideoEntry(c as LibraryVideo),
  ];

  /// The one subfolder it holds when it holds nothing else; null otherwise.
  _Dir? get _loneDir => switch (children) {
    [final _Dir only] => only,
    _ => null,
  };

  /// This folder as a card: its one video, or a [VideoFolder] that opens past
  /// any lone subfolders straight to where the videos are.
  LibraryEntry entry() {
    final names = [name];
    var opened = this;
    for (var only = opened._loneDir; only != null; only = opened._loneDir) {
      names.add(only.name);
      opened = only;
    }
    final videos = opened.videos;
    if (videos.length == 1) return VideoEntry(videos.single);
    return VideoFolder(
      path: opened.path,
      names: names,
      entries: opened.entries(),
      videos: videos,
    );
  }
}
