import 'dart:async';

import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/state/app_cubit.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/entities/transcription.dart';
import 'package:learnflex/features/subtitles/domain/repositories/transcription_repository.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/transcription_state.dart';

/// One film's speech-recognition subtitles: started on request, with progress
/// and a way to stop.
///
/// One of these belongs to one file. The track it makes goes in the state rather
/// than into a callback, so whoever offers it reads it the way it reads
/// everything else.
class TranscriptionCubit extends AppCubit<TranscriptionState> {
  TranscriptionCubit(this._transcriptions, {required this.mediaId})
    : super(const TranscriptionState());

  final TranscriptionRepository _transcriptions;

  /// The open file whose audio is being recognized.
  final String mediaId;

  StreamSubscription<Result<TranscriptionEvent>>? _events;

  /// Starts recognizing. A film recognized in an earlier session comes back
  /// already done, with its track and nothing to listen for.
  Future<void> start() async {
    emit(
      state.copyWith(
        running: true,
        progress: 0,
        secondsLeft: null,
        error: null,
        failed: false,
        finished: false,
      ),
    );
    final started = await _transcriptions.start(mediaId);
    if (isClosed) return;
    switch (started) {
      case Right(value: final done) when done.done && done.source != null:
        _finish(done.source);
      case Right():
        _listen();
      case Left(value: final failure):
        _stop(failure.message, failed: true);
    }
  }

  /// Stops it. Nothing is saved for a transcription, so a later [start] begins
  /// again from nothing.
  Future<void> cancel() async {
    if (state.running) unawaited(_transcriptions.cancel(mediaId));
    _stop(null);
  }

  void _listen() {
    _events?.cancel();
    _events = _transcriptions
        .events(mediaId)
        .listen(
          _onEvent,
          onError: (Object error) => _stop('$error', failed: true),
          cancelOnError: true,
        );
  }

  void _onEvent(Result<TranscriptionEvent> event) {
    if (isClosed) return;
    switch (event) {
      case Left(value: final failure):
        _stop(failure.message, failed: true);
      case Right(value: final value):
        switch (value) {
          case TranscriptionProgress(
            step: final step,
            progress: final progress,
            secondsLeft: final secondsLeft,
          ):
            emit(
              state.copyWith(
                step: step,
                progress: progress,
                secondsLeft: secondsLeft,
              ),
            );
          case TranscriptionSucceeded(source: final source):
            _finish(source);
          case TranscriptionFailed(error: final error):
            _stop(error, failed: true);
          case TranscriptionStopped():
            _stop(null);
        }
    }
  }

  void _finish(SubtitleSource? source) {
    if (isClosed) return;
    _events?.cancel();
    _events = null;
    emit(
      state.copyWith(
        running: false,
        source: source,
        failed: false,
        finished: true,
      ),
    );
  }

  /// Stops it. [message] is why, when there is a reason; `failed` tells a
  /// failure apart from a cancellation or an idle deck, which say nothing.
  void _stop(String? message, {bool failed = false}) {
    if (isClosed) return;
    _events?.cancel();
    _events = null;
    emit(
      state.copyWith(
        running: false,
        error: message,
        failed: failed,
        finished: false,
      ),
    );
  }

  @override
  Future<void> close() {
    _events?.cancel();
    _events = null;
    return super.close();
  }
}
