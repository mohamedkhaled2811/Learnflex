import 'package:equatable/equatable.dart';

/// What ffprobe made of a file that would not play (SPEC › Video playback):
/// the container, the streams inside it, and ffprobe's own words when it has
/// any to say.
///
/// The player draws it under its error line, so a learner can see the streams
/// the engine refused rather than only being told it failed.
class MediaProbe extends Equatable {
  const MediaProbe({this.container, this.error, this.streams = const []});

  /// A file ffprobe was never reached for — the sidecar is not answering, or
  /// answered with something that is not a probe.
  const MediaProbe.unreadable(String message)
    : container = null,
      error = message,
      streams = const [];

  /// "Matroska / WebM", as ffprobe names it.
  final String? container;

  /// ffprobe's own words about what is wrong with the file.
  final String? error;

  /// Every stream it found. It can read these and still call the file damaged,
  /// which is why an error is drawn beside them rather than instead of them.
  final List<ProbeStream> streams;

  @override
  List<Object?> get props => [container, error, streams];
}

/// One stream inside a file: what it is, and what it takes to decode.
class ProbeStream extends Equatable {
  const ProbeStream({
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

  @override
  List<Object?> get props => [
    index,
    type,
    codec,
    profile,
    width,
    height,
    pixelFormat,
    channels,
    language,
  ];
}
