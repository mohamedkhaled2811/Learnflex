import 'package:learnflex/features/library/domain/entities/library_folder.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/domain/entities/resume_point.dart';

/// `GET /library` as the sidecar answers it: one folder, the videos in it, the
/// folders around it, and the video to resume.
///
/// It is all one tree, so it is all one file. Each DTO holds the wire's shape —
/// milliseconds, a status as a word, counts that may be absent — and [toDomain]
/// is the one place those become durations, enums and the entities the library
/// screen draws. Nothing above this file knows that `position_ms` exists.
///
/// One field is not on the wire at all: a video's still is a file on this
/// machine, so [LibraryVideoDto.fromJson] takes a [thumbnailOf] lookup the way
/// [LibraryVideo.fromJson] used to, rather than inventing a key for it.
class LibraryFolderDto {
  factory LibraryFolderDto.fromJson(
    Map<String, dynamic> json, {
    String? Function(String path)? thumbnailOf,
  }) => LibraryFolderDto(
    path: json['path'] as String,
    name: json['name'] as String,
    parent: switch (json['parent']) {
      final Map<String, dynamic> parent => FolderLinkDto.fromJson(parent),
      _ => null,
    },
    siblings: _links(json['siblings']),
    children: _links(json['children']),
    videos: [
      for (final video in json['videos'] as List)
        LibraryVideoDto.fromJson(
          video as Map<String, dynamic>,
          thumbnail: thumbnailOf?.call(video['path'] as String),
        ),
    ],
    resume: switch (json['resume']) {
      final Map<String, dynamic> resume => ResumePointDto.fromJson(resume),
      _ => null,
    },
  );

  static List<FolderLinkDto> _links(Object? payload) => [
    for (final link in payload as List)
      FolderLinkDto.fromJson(link as Map<String, dynamic>),
  ];

  const LibraryFolderDto({
    required this.path,
    required this.name,
    this.parent,
    this.siblings = const [],
    this.children = const [],
    this.videos = const [],
    this.resume,
  });

  final String path;
  final String name;

  /// Null at the root of a drive.
  final FolderLinkDto? parent;

  final List<FolderLinkDto> siblings;
  final List<FolderLinkDto> children;
  final List<LibraryVideoDto> videos;
  final ResumePointDto? resume;

  LibraryFolder toDomain() => LibraryFolder(
    path: path,
    name: name,
    parent: parent?.toDomain(),
    siblings: [for (final link in siblings) link.toDomain()],
    children: [for (final link in children) link.toDomain()],
    videos: [for (final video in videos) video.toDomain()],
    resume: resume?.toDomain(),
  );
}

/// Another folder the library can go to. The one above a folder carries no
/// count — the sidecar only counts the siblings and the children — so a missing
/// count is zero rather than an error.
class FolderLinkDto {
  const FolderLinkDto({required this.path, required this.name, this.count = 0});

  factory FolderLinkDto.fromJson(Map<String, dynamic> json) => FolderLinkDto(
    path: json['path'] as String,
    name: json['name'] as String,
    count: json['count'] as int? ?? 0,
  );

  final String path;
  final String name;
  final int count;

  FolderLink toDomain() => FolderLink(path: path, name: name, count: count);
}

/// One video in a folder, with what the learner has done with it.
class LibraryVideoDto {
  const LibraryVideoDto({
    required this.path,
    required this.file,
    required this.title,
    required this.positionMs,
    required this.hasSubtitles,
    required this.savedWords,
    this.episode,
    this.durationMs,
    this.status = 'new',
    this.subtitles = const [],
    this.knownPercent,
    this.newWords,
    this.thumbnail,
  });

  factory LibraryVideoDto.fromJson(
    Map<String, dynamic> json, {
    String? thumbnail,
  }) => LibraryVideoDto(
    path: json['path'] as String,
    file: json['file'] as String,
    title: json['title'] as String,
    episode: json['episode'] as int?,
    durationMs: json['duration_ms'] as int?,
    positionMs: json['position_ms'] as int,
    status: json['status'] as String,
    subtitles: (json['subtitles'] as List).cast<String>(),
    hasSubtitles: json['has_subtitles'] as bool,
    knownPercent: json['known_pct'] as int?,
    newWords: json['new_words'] as int?,
    savedWords: json['saved_words'] as int,
    thumbnail: thumbnail,
  );

  final String path;
  final String file;
  final String title;
  final int? episode;

  /// Null when ffprobe could not read it.
  final int? durationMs;

  final int positionMs;

  /// `new`, `progress` or `watched`.
  final String status;

  final List<String> subtitles;
  final bool hasSubtitles;
  final int? knownPercent;
  final int? newWords;
  final int savedWords;

  /// Not on the wire: found on this machine by path.
  final String? thumbnail;

  LibraryVideo toDomain() => LibraryVideo(
    path: path,
    file: file,
    title: title,
    episode: episode,
    duration: switch (durationMs) {
      final int ms => Duration(milliseconds: ms),
      _ => null,
    },
    position: Duration(milliseconds: positionMs),
    status: switch (status) {
      'progress' => VideoStatus.inProgress,
      'watched' => VideoStatus.watched,
      _ => VideoStatus.unwatched,
    },
    subtitles: subtitles,
    hasSubtitles: hasSubtitles,
    knownPercent: knownPercent,
    newWords: newWords,
    savedWords: savedWords,
    thumbnail: thumbnail,
  );
}

/// The video opened last in a folder, and the words waiting after it.
class ResumePointDto {
  const ResumePointDto({
    required this.path,
    required this.minutes,
    required this.count,
    this.words = const [],
  });

  factory ResumePointDto.fromJson(Map<String, dynamic> json) {
    final upcoming = json['upcoming'] as Map<String, dynamic>;
    return ResumePointDto(
      path: json['path'] as String,
      minutes: upcoming['minutes'] as int,
      count: upcoming['count'] as int,
      words: [
        for (final word in upcoming['words'] as List)
          UpcomingWordDto.fromJson(word as Map<String, dynamic>),
      ],
    );
  }

  final String path;
  final int minutes;
  final int count;
  final List<UpcomingWordDto> words;

  ResumePoint toDomain() => ResumePoint(
    path: path,
    minutes: minutes,
    count: count,
    words: [for (final word in words) word.toDomain()],
  );
}

/// One word heard soon after the saved position.
class UpcomingWordDto {
  const UpcomingWordDto({
    required this.term,
    required this.translation,
    required this.type,
    required this.atMs,
  });

  factory UpcomingWordDto.fromJson(Map<String, dynamic> json) =>
      UpcomingWordDto(
        term: json['term'] as String,
        // A card that has not been translated yet still counts as a word
        // waiting, so the row is drawn without a translation rather than not at
        // all.
        translation: json['translation'] as String? ?? '',
        type: json['type'] as String,
        atMs: json['at_ms'] as int,
      );

  final String term;
  final String translation;
  final String type;
  final int atMs;

  UpcomingWord toDomain() => UpcomingWord(
    term: term,
    translation: translation,
    type: type,
    at: Duration(milliseconds: atMs),
  );
}
