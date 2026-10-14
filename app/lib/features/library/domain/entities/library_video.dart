import 'package:equatable/equatable.dart';

/// How far the learner got in a video: never finished nor started, partway,
/// or played to the end.
enum VideoStatus { unwatched, inProgress, watched }

/// A video file in a library folder, with what the learner did with it.
class LibraryVideo extends Equatable {
  const LibraryVideo({
    required this.path,
    required this.file,
    required this.title,
    this.episode,
    this.duration,
    this.position = Duration.zero,
    this.status = VideoStatus.unwatched,
    this.subtitles = const [],
    this.hasSubtitles = false,
    this.knownPercent,
    this.newWords,
    this.savedWords = 0,
    this.thumbnail,
  });

  /// [thumbnail] is not in the JSON: the data layer finds it on this machine.
  factory LibraryVideo.fromJson(Map<String, dynamic> j, {String? thumbnail}) =>
      LibraryVideo(
        path: j['path'] as String,
        file: j['file'] as String,
        title: j['title'] as String,
        episode: j['episode'] as int?,
        duration: switch (j['duration_ms']) {
          final int ms => Duration(milliseconds: ms),
          _ => null,
        },
        position: Duration(milliseconds: j['position_ms'] as int),
        status: switch (j['status']) {
          'progress' => VideoStatus.inProgress,
          'watched' => VideoStatus.watched,
          _ => VideoStatus.unwatched,
        },
        subtitles: (j['subtitles'] as List).cast<String>(),
        hasSubtitles: j['has_subtitles'] as bool,
        knownPercent: j['known_pct'] as int?,
        newWords: j['new_words'] as int?,
        savedWords: j['saved_words'] as int,
        thumbnail: thumbnail,
      );

  final String path;

  /// The file's name, with its extension.
  final String file;

  /// The file's name without its extension.
  final String title;

  /// The episode number in an `S01E04` name; null for anything else.
  final int? episode;

  /// Null when ffprobe could not read it.
  final Duration? duration;

  /// The saved playback position; zero when not started or finished.
  final Duration position;

  final VideoStatus status;

  /// The language codes of its text subtitle tracks, upper-case.
  final List<String> subtitles;

  /// Whether it has a text subtitle track to take words from.
  final bool hasSubtitles;

  /// The share of its words the learner knows; null until it was analysed.
  final int? knownPercent;

  /// Rare words the learner does not know yet; null until it was analysed.
  final int? newWords;

  /// Words the learner saved from it.
  final int savedWords;

  /// An image file of a still from it; null shows the placeholder frame.
  final String? thumbnail;

  /// Time left from the saved position; null without a duration.
  Duration? get left => duration == null ? null : duration! - position;

  @override
  List<Object?> get props => [
    path,
    file,
    title,
    episode,
    duration,
    position,
    status,
    subtitles,
    hasSubtitles,
    knownPercent,
    newWords,
    savedWords,
    thumbnail,
  ];
}
