import 'package:equatable/equatable.dart';

/// One audio track the engine found in the open file (SPEC › Video playback):
/// what the tracks menu names and what selecting one is done by.
///
/// It is the app's own type and not the engine's, so the shape the menu draws
/// and the shape the cubit switches between are one value type, and the
/// engine's spelling of a track stays in the adapter that read it.
class PlayerTrack extends Equatable {
  const PlayerTrack({
    required this.id,
    this.title,
    this.language,
    this.codec,
    this.channels,
    this.isDefault = false,
  });

  /// The engine's id for the track.
  final String id;

  final String? title;

  /// The stream's own language tag, which is not always the file's language.
  final String? language;

  final String? codec;

  /// How many channels it carries: 2 stereo, 6 five point one, 8 seven point
  /// one. Null while the engine has not read the stream.
  final int? channels;

  final bool isDefault;

  @override
  List<Object?> get props => [id, title, language, codec, channels, isDefault];
}
