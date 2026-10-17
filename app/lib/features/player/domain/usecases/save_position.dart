import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/player/domain/repositories/media_repository.dart';

/// A file is treated as finished within this much of its end, so watching to
/// the credits and quitting starts it over rather than resuming at the credits.
const _finishedWithin = Duration(seconds: 10);

/// Where a save made at [position] in a file of [duration] should store it, or
/// null when the save must be held back.
///
/// It is held back while the offer to resume is still unanswered, because
/// storing now would overwrite the very spot being offered, and while the
/// engine has not read the file's length, because then nothing is known about
/// where playback is in it.
({Duration position, bool finished})? positionToSave({
  required Duration duration,
  required Duration position,
  required bool resumeOffered,
}) {
  if (resumeOffered || duration <= Duration.zero) return null;
  final finished = duration - position < _finishedWithin;
  return (position: finished ? Duration.zero : position, finished: finished);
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
    required bool resumeOffered,
  }) async {
    final id = mediaId;
    final to = positionToSave(
      duration: duration,
      position: position,
      resumeOffered: resumeOffered,
    );
    if (id == null || to == null) return null;
    return _media.savePosition(
      id,
      position: to.position,
      finished: to.finished,
    );
  }
}
