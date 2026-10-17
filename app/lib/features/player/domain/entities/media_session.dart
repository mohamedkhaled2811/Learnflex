import 'package:equatable/equatable.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

/// One opened file as the sidecar knows it (SPEC › Player UI): its id, where
/// playback stopped last time, how far the subtitles run ahead, how far to turn
/// the picture, and the subtitle tracks it holds.
///
/// The app never opens the sidecar's database, so this is the whole of what it
/// learns about a file by opening it.
class MediaSession extends Equatable {
  const MediaSession({
    required this.mediaId,
    this.savedPosition = Duration.zero,
    this.subtitleOffset = Duration.zero,
    this.rotate = 0,
    this.sources = const [],
  });

  /// The sidecar's id for the file, which every later request is made as.
  final String mediaId;

  /// Where playback got to last time. Zero for a file never started and for one
  /// watched to its end.
  final Duration savedPosition;

  /// How far the file's subtitles run ahead of its audio. Negative when they
  /// run behind, which is the usual case for a fan-made subtitle.
  final Duration subtitleOffset;

  /// Clockwise degrees to turn the picture, read from the file's rotation tag.
  /// The app turns it: libmpv's CPU output path crashes on rotated frames.
  final int rotate;

  /// Every subtitle track the file has, beside it and inside it.
  final List<SubtitleSource> sources;

  /// A saved spot this close to the start is not worth offering.
  static const resumeAfter = Duration(seconds: 5);

  /// Whether the saved position is far enough in to be worth offering.
  bool get resumable => savedPosition > resumeAfter;

  @override
  List<Object?> get props => [
    mediaId,
    savedPosition,
    subtitleOffset,
    rotate,
    sources,
  ];
}
