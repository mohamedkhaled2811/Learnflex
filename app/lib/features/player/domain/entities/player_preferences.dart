import 'package:equatable/equatable.dart';

/// The two settings the player itself keeps (SPEC › Player UI and Subtitle
/// pipeline): pausing on a line with a word the learner does not know, and the
/// speech-recognition model used when a file has no text track.
///
/// They are the player's own, not a profile's: they say how the app behaves
/// rather than what a learner knows, so they are stored with the interface's
/// other preferences and not in the profile tables.
class PlayerPreferences extends Equatable {
  const PlayerPreferences({
    this.pauseOnUnknown = false,
    this.whisperModel = defaultWhisperModel,
  });

  /// The model a first run recognizes speech with. Larger is slower and better.
  static const defaultWhisperModel = 'small';

  /// Stop at the start of any line holding a word the learner does not know.
  final bool pauseOnUnknown;

  /// `small`, `medium` or `large-v3` (SPEC › Subtitle pipeline).
  final String whisperModel;

  PlayerPreferences copyWith({bool? pauseOnUnknown, String? whisperModel}) =>
      PlayerPreferences(
        pauseOnUnknown: pauseOnUnknown ?? this.pauseOnUnknown,
        whisperModel: whisperModel ?? this.whisperModel,
      );

  @override
  List<Object?> get props => [pauseOnUnknown, whisperModel];
}
