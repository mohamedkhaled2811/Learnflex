import 'dart:async';

import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/subtitles/domain/entities/transcription.dart';

/// Subtitles made from the film's own audio by speech recognition.
///
/// One job per file: it is started on request, it reports how far it has got,
/// and it ends by handing back a track.
abstract interface class TranscriptionRepository {
  /// Starts the recognition for [mediaId]. A film recognised in an earlier
  /// session comes back already done, with its track.
  Future<Result<TranscriptionStarted>> start(String mediaId);

  /// How the recognition is getting on: progress while a step runs, the track
  /// when it finishes, and why when it cannot.
  Stream<Result<TranscriptionEvent>> events(String mediaId);

  /// Stops it. Nothing is saved for a transcription, so a later [start] begins
  /// again.
  Future<Result<Unit>> cancel(String mediaId);
}
