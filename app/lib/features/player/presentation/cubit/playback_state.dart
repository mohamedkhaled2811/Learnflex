import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';
import 'package:learnflex/features/player/domain/entities/media_probe.dart';
import 'package:learnflex/features/player/domain/entities/media_session.dart';
import 'package:learnflex/features/player/domain/entities/player_preferences.dart';

/// Why playback is in trouble: the engine's own words, or the watchdog's
/// finding that the position stopped moving.
sealed class PlaybackError extends Equatable {
  const PlaybackError();
}

/// The first error the engine reported for this file.
class EngineError extends PlaybackError {
  const EngineError(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

/// The file plays but the position has not moved: a warning the engine did not
/// treat as an error, which would otherwise leave the learner looking at a
/// frozen frame with nothing to explain it.
class StuckError extends PlaybackError {
  const StuckError(this.at);

  /// Where playback is stuck, in player time.
  final Duration at;

  @override
  List<Object?> get props => [at];
}

/// The open file, and everything the player has learned about it.
///
/// What the engine is doing moment to moment — playing, volume, rate, the
/// tracks — is not here. Those change under their own widgets, which read
/// [VideoPlayerRepository.state] and rebuild alone, rather than re-drawing the
/// whole screen.
class PlaybackState extends Equatable {
  const PlaybackState({
    this.path,
    this.session,
    this.preferences = const PlayerPreferences(),
    this.prewatch = false,
    this.registering = false,
    this.resumeOffer,
    this.probe,
    this.error,
    this.errorDismissed = false,
  });

  /// The file the screen opened.
  final String? path;

  /// What the sidecar knows about it, once it has answered. Null while it is
  /// still registering, and for a file it never registered.
  final MediaSession? session;

  final PlayerPreferences preferences;

  /// The pre-watch screen is still up; false is watching.
  final bool prewatch;

  /// The sidecar is being asked about the open file.
  final bool registering;

  /// The saved spot being offered, while the offer is unanswered. Answering
  /// it, starting to watch, or playback starting takes it as a resume to that
  /// spot; seeking puts a landed spot in its place; until one of those, that
  /// spot is left untouched in the sidecar.
  final Duration? resumeOffer;

  /// ffprobe's view of the file, asked for once the engine refused it.
  final MediaProbe? probe;

  final PlaybackError? error;

  /// The learner has put the error away: it is not shown again for this file.
  final bool errorDismissed;

  /// The file's name, without its folders.
  String get title {
    final at = path;
    if (at == null) return '';
    return at.split(_separator).last;
  }

  static final _separator = RegExp(r'[/\\]');

  PlaybackState copyWith({
    Object? path = unset,
    Object? session = unset,
    PlayerPreferences? preferences,
    bool? prewatch,
    bool? registering,
    Object? resumeOffer = unset,
    Object? probe = unset,
    Object? error = unset,
    bool? errorDismissed,
  }) => PlaybackState(
    path: identical(path, unset) ? this.path : path as String?,
    session: identical(session, unset)
        ? this.session
        : session as MediaSession?,
    preferences: preferences ?? this.preferences,
    prewatch: prewatch ?? this.prewatch,
    registering: registering ?? this.registering,
    resumeOffer: identical(resumeOffer, unset)
        ? this.resumeOffer
        : resumeOffer as Duration?,
    probe: identical(probe, unset) ? this.probe : probe as MediaProbe?,
    error: identical(error, unset) ? this.error : error as PlaybackError?,
    errorDismissed: errorDismissed ?? this.errorDismissed,
  );

  @override
  List<Object?> get props => [
    path,
    session,
    preferences,
    prewatch,
    registering,
    resumeOffer,
    probe,
    error,
    errorDismissed,
  ];
}
