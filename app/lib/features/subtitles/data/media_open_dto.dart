import 'package:learnflex/features/subtitles/data/subtitle_dto.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

/// `POST /media/open`: the file the sidecar has just registered.
///
/// It lives in the subtitles feature because the one thing the app reads out of
/// it that has a value type behind it is the track list — the rest is the file's
/// id, where playback stopped, how far the subtitles run ahead, and how far to
/// turn the picture, all of which the player reads once and keeps in its state.
///
/// Two of the numbers are nullable on the wire and are read as zero here. The
/// sidecar's `media` table allowed null for them in its first schema, so a file
/// opened from before the column had a default answers null, and `as int` on a
/// null is how a file that opens fine everywhere else fails to start.
class MediaOpenDto {
  const MediaOpenDto({
    required this.mediaId,
    required this.lastPositionMs,
    required this.subtitleOffsetMs,
    required this.rotate,
    this.subtitleSources = const [],
  });

  factory MediaOpenDto.fromJson(Map<String, dynamic> json) => MediaOpenDto(
    mediaId: json['media_id'] as String,
    lastPositionMs: json['last_position_ms'] as int? ?? 0,
    subtitleOffsetMs: json['subtitle_offset_ms'] as int? ?? 0,
    // Clockwise degrees to turn the picture for display. The app turns it
    // itself; libmpv 0.34 crashes rotating on the CPU path.
    rotate: json['rotate'] as int? ?? 0,
    subtitleSources: [
      for (final source in json['subtitle_sources'] as List? ?? const [])
        SubtitleSourceDto.fromJson(source as Map<String, dynamic>).toDomain(),
    ],
  );

  /// The sidecar's id for the file, which every later request is made as.
  final String mediaId;

  final int lastPositionMs;
  final int subtitleOffsetMs;
  final int rotate;

  /// Every subtitle track the file has, beside it and inside it.
  final List<SubtitleSource> subtitleSources;

  /// Where playback got to last time. Zero for a file not started or finished.
  Duration get lastPosition => Duration(milliseconds: lastPositionMs);

  /// How far the file's subtitles run ahead of its audio. Negative when they
  /// run behind, which is the usual case for a fan-made subtitle.
  Duration get subtitleOffset => Duration(milliseconds: subtitleOffsetMs);
}
