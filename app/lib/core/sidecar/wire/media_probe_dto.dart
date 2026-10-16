/// `POST /media/probe`: ffprobe's view of a file, shown when it will not play.
///
/// The sidecar answers with a summary rather than ffprobe's own output
/// (`sidecar/services/media/probe.py`), which is what makes this typeable at
/// all. Only the fields the player's error sheet draws are held.
class MediaProbeDto {
  const MediaProbeDto({this.container, this.error, this.streams = const []});

  factory MediaProbeDto.fromJson(Map<String, dynamic> json) => MediaProbeDto(
    container: json['container'] as String?,
    // ffprobe can read the streams and still call the file damaged, so an error
    // is drawn under them rather than instead of them.
    error: json['error'] as String?,
    streams: [
      for (final stream in json['streams'] as List? ?? const [])
        MediaProbeStreamDto.fromJson(stream as Map<String, dynamic>),
    ],
  );

  /// A file the app cannot reach ffprobe at all — the sidecar is not answering,
  /// or answered with something that is not a probe.
  const MediaProbeDto.unreadable(String message) : container = null, error = message, streams = const [];

  /// "Matroska / WebM", as ffprobe names it.
  final String? container;

  /// ffprobe's own words about what is wrong with the file.
  final String? error;

  final List<MediaProbeStreamDto> streams;
}

/// One stream inside a file: what it is, and what it takes to decode.
class MediaProbeStreamDto {
  const MediaProbeStreamDto({
    required this.index,
    required this.type,
    this.codec,
    this.profile,
    this.width,
    this.height,
    this.pixelFormat,
    this.channels,
    this.language,
  });

  factory MediaProbeStreamDto.fromJson(Map<String, dynamic> json) =>
      MediaProbeStreamDto(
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
}