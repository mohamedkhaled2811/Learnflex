import 'package:equatable/equatable.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/domain/entities/resume_point.dart';

/// Another folder the library can go to, and how many videos it holds.
class FolderLink extends Equatable {
  const FolderLink({required this.path, required this.name, this.count = 0});

  factory FolderLink.fromJson(Map<String, dynamic> j) => FolderLink(
    path: j['path'] as String,
    name: j['name'] as String,
    count: j['count'] as int? ?? 0,
  );

  final String path;
  final String name;
  final int count;

  @override
  List<Object?> get props => [path, name, count];
}

/// A folder of videos as the library shows it: its videos, the folders around
/// it, and the one to resume.
class LibraryFolder extends Equatable {
  const LibraryFolder({
    required this.path,
    required this.name,
    this.parent,
    this.siblings = const [],
    this.children = const [],
    this.videos = const [],
    this.resume,
  });

  /// [thumbnailOf] finds a video's still by its path.
  factory LibraryFolder.fromJson(
    Map<String, dynamic> j, {
    String? Function(String path)? thumbnailOf,
  }) {
    List<FolderLink> links(String key) => [
      for (final f in j[key] as List)
        FolderLink.fromJson(f as Map<String, dynamic>),
    ];
    return LibraryFolder(
      path: j['path'] as String,
      name: j['name'] as String,
      parent: switch (j['parent']) {
        final Map<String, dynamic> p => FolderLink.fromJson(p),
        _ => null,
      },
      siblings: links('siblings'),
      children: links('children'),
      videos: [
        for (final v in j['videos'] as List)
          LibraryVideo.fromJson(
            v as Map<String, dynamic>,
            thumbnail: thumbnailOf?.call(v['path'] as String),
          ),
      ],
      resume: switch (j['resume']) {
        final Map<String, dynamic> r => ResumePoint.fromJson(r),
        _ => null,
      },
    );
  }

  final String path;
  final String name;

  /// Null at the root of a drive.
  final FolderLink? parent;

  /// The folders beside this one that hold videos, this one included.
  final List<FolderLink> siblings;

  /// The folders inside this one that hold videos.
  final List<FolderLink> children;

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

  @override
  List<Object?> get props => [
    path,
    name,
    parent,
    siblings,
    children,
    videos,
    resume,
  ];
}
