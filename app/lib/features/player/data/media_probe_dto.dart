import 'package:learnflex/features/player/domain/entities/media_probe.dart';

/// `POST /media/probe`: ffprobe's view of a file, shown when it will not play.
///
/// The sidecar answers with a summary rather than ffprobe's own output
/// (`sidecar/services/media/probe.py`), which is what makes this typeable at
/// all. Only the fields the player's error sheet draws are held.
class MediaProbeDto {
  const MediaProbeDto({this.container, this.error, this.streams = const []});

  factory MediaProbeDto.fromJson(Map<String, dynamic> json) => MediaProbeDto(
    container: json['container'] as String?,
    error: json['error'] as String?,
    streams: [
      for (final stream in json['streams'] as List? ?? const [])
        ProbeStreamDto.fromJson(stream as Map<String, dynamic>),
    ],
  );

  /// "Matroska / WebM", as ffprobe names it.
  final String? container;

  /// ffprobe's own words about what is wrong with the file.
  final String? error;

  final List<ProbeStreamDto> streams;

  MediaProbe toDomain() => MediaProbe(
    container: container,
    error: error,
    streams: [for (final stream in streams) stream.toDomain()],
  );
}

/// One stream inside a file: what it is, and what it takes to decode.
class ProbeStreamDto {
  const ProbeStreamDto({
    this.index,
    this.type,
    this.codec,
    this.profile,
    this.width,
    this.height,
    this.pixelFormat,
    this.channels,
    this.language,
  });

  factory ProbeStreamDto.fromJson(Map<String, dynamic> json) =>
      ProbeStreamDto(
        index: json['index'] as int?,
        // ffprobe calls it codec_type; the sheet says "type".
        type: json['type'] as String?,
        codec: json['codec'] as String?,
        profile: json['profile'] as String?,
        width: json['width'] as int?,
        height: json['height'] as int?,
        pixelFormat: json['pix_fmt'] as String?,
        channels: json['channels'] as int?,
        language: json['language'] as String?,
      );

  final int? index;

  /// video, audio or subtitle.
  final String? type;

  final String? codec;
  final String? profile;

  /// Null for a stream with no picture.
  final int? width;
  final int? height;

  final String? pixelFormat;
  final int? channels;

  /// The stream's own language tag, which is not always the file's language.
  final String? language;

  ProbeStream toDomain() => ProbeStream(
    index: index,
    type: type,
    codec: codec,
    profile: profile,
    width: width,
    height: height,
    pixelFormat: pixelFormat,
    channels: channels,
    language: language,
  );
}
