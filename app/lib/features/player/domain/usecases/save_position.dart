import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/player/domain/repositories/media_repository.dart';

/// A file is treated as finished within this much of its end, so watching to
/// the credits and quitting starts it over rather than resuming at the credits.
const _finishedWithin = Duration(seconds: 10);

/// Why a position is being written, and so what [positionToSave] may store.
enum SaveReason {
  /// Where playback actually is. Written only once watching has started for
  /// the file in this visit, so opening a file and leaving it again — or
  /// putting its resume offer away — never overwrites the spot being offered
  /// with the start the engine opened at.
  watching,

  /// The learner confirmed the spot that was offered. That spot is written
  /// as it stands, finished only when it is already within [_finishedWithin]
  /// of the end.
  resumed,

  /// The learner chose to start over. The start is written whatever playback
  /// is doing, so the cleared state stands even if the film is never played.
  cleared,
}

/// What a save should store, or null when no save may be made.
///
/// A [SaveReason.watching] save stores the position while the film has a way
/// to run, the start when it is within [_finishedWithin] of the end, and
/// nothing before watching has started or before the engine has read the
/// length. A [SaveReason.resumed] save stores its spot the same way, except
/// that a length not yet read keeps the spot unfinished rather than holding
/// the save back. A [SaveReason.cleared] save always stores the start,
/// unfinished.
({Duration position, bool finished})? positionToSave({
  required Duration duration,
  required Duration position,
  required SaveReason reason,
  required bool watchingStarted,
}) {
  final at = position.isNegative ? Duration.zero : position;
  return switch (reason) {
    SaveReason.cleared => (position: Duration.zero, finished: false),
    SaveReason.resumed => _spot(duration, at),
    SaveReason.watching =>
      watchingStarted ? _spot(duration, at, holdWithoutLength: true) : null,
  };
}

/// The spot a save stores, finished when it is within [_finishedWithin] of
/// the end. Without a length read yet, the spot goes unfinished unless
/// [holdWithoutLength] holds the save back instead.
({Duration position, bool finished})? _spot(
  Duration duration,
  Duration at, {
  bool holdWithoutLength = false,
}) {
  if (duration <= Duration.zero) {
    return holdWithoutLength ? null : (position: at, finished: false);
  }
  final finished = duration - at < _finishedWithin;
  return (position: finished ? Duration.zero : at, finished: finished);
}

/// Saves where playback is, under the file the sidecar knows it by.
class SavePosition {
  const SavePosition(this._media);

  final MediaRepository _media;

  /// Answers the failure when the save failed, and null when there was nothing
  /// to save — no file registered, or a save [positionToSave] held back.
  Future<Result<Unit>?> call({
    required String? mediaId,
    required Duration duration,
    required Duration position,
    required SaveReason reason,
    required bool watchingStarted,
  }) async {
    final id = mediaId;
    final to = positionToSave(
      duration: duration,
      position: position,
      reason: reason,
      watchingStarted: watchingStarted,
    );
    if (id == null || to == null) return null;
    return _media.savePosition(
      id,
      position: to.position,
      finished: to.finished,
    );
  }
}
