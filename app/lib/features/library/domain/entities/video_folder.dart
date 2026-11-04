import 'package:equatable/equatable.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';

/// One card in the library's grid: a video, or a folder that holds more than
/// one.
sealed class LibraryEntry extends Equatable {
  const LibraryEntry();

  /// Every video the entry stands for, in the order they are watched.
  List<LibraryVideo> get videos;
}

/// A video shown on its own: it sits in the folder being browsed, or it is the
/// only video its folder holds.
final class VideoEntry extends LibraryEntry {
  const VideoEntry(this.video);

  final LibraryVideo video;

  @override
  List<LibraryVideo> get videos => [video];

  @override
  List<Object?> get props => [video];
}

/// A folder holding more than one video, its subfolders included; the library
/// root is one with no [names].
final class VideoFolder extends LibraryEntry {
  const VideoFolder({
    required this.path,
    this.names = const [],
    this.entries = const [],
    this.videos = const [],
  });

  /// The folder that opens: the last of [names].
  final String path;

  /// The folder's name, then the name of each lone subfolder it leads straight
  /// into: `[Stranger Things, Season 5]`.
  final List<String> names;

  /// What the folder shows when opened: its videos, and its subfolders that
  /// hold more than one, each subfolder holding one video shown as that video.
  final List<LibraryEntry> entries;

  @override
  final List<LibraryVideo> videos;

  /// The name on its card.
  String get name => names.first;

  /// Whether every entry is a numbered episode, so the section reads
  /// "Episodes".
  bool get isSeries =>
      entries.isNotEmpty &&
      entries.every((e) => e is VideoEntry && e.video.episode != null);

  /// How many of its videos were played to the end.
  int get watched =>
      videos.where((v) => v.status == VideoStatus.watched).length;

  /// The video to play next: the first in progress, else the first not
  /// watched; null when every one was watched.
  LibraryVideo? get next {
    for (final v in videos) {
      if (v.status == VideoStatus.inProgress) return v;
    }
    for (final v in videos) {
      if (v.status == VideoStatus.unwatched) return v;
    }
    return null;
  }

  /// The share of words known across the videos analysed so far; null until
  /// one is.
  int? get knownPercent {
    final known = [
      for (final v in videos)
        if (v.knownPercent != null) v.knownPercent!,
    ];
    if (known.isEmpty) return null;
    return (known.reduce((a, b) => a + b) / known.length).round();
  }

  /// The subfolder among its entries opened at [path]; null when none is.
  VideoFolder? folderAt(String path) {
    for (final e in entries) {
      if (e is VideoFolder && e.path == path) return e;
    }
    return null;
  }

  @override
  List<Object?> get props => [path, names, entries, videos];
}
