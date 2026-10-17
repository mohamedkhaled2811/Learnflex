import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/subtitles/data/transcribe_dto.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

/// Speech-recognition subtitles for one file: started on request, with progress, time left and
/// cancel. [onDone] gets the new subtitle source to load.
///
/// [l10n] is the text the progress line is written in, read when the object is
/// made (one is made per file opened).
class Speech extends ChangeNotifier {
  Speech(this.sidecar, this.mediaId, this.l10n, this.onDone);

  final SidecarClient sidecar;
  final String mediaId;
  final AppLocalizations l10n;
  final void Function(SubtitleSource source) onDone;
  bool running = false;
  String step = 'recognize'; // or 'download' (first use of a model size)
  double progress = 0;
  int? secondsLeft;
  String? error;
  StreamSubscription<Map<String, dynamic>>? _events;

  Future<void> start() async {
    running = true;
    error = null;
    progress = 0;
    secondsLeft = null;
    notifyListeners();
    try {
      final started = TranscribeStartedDto.fromJson(
        await sidecar.send('POST', '/transcribe', {'media_id': mediaId}),
      ).toDomain();
      final made = started.source;
      if (started.done && made != null) return _finish(made);
      _events = sidecar
          .events('/transcribe/$mediaId/events')
          .listen(
            _onEvent,
            onError: (Object e) => _stop('$e'),
            cancelOnError: true,
          );
    } catch (e) {
      _stop('$e');
    }
  }

  void _onEvent(Map<String, dynamic> event) {
    switch (TranscribeEventDto.fromJson(event)) {
      case TranscribeProgressEventDto(
        step: final step,
        progress: final progress,
        secondsLeft: final secondsLeft,
      ):
        this.step = step;
        this.progress = progress;
        this.secondsLeft = secondsLeft;
        notifyListeners();
      case TranscribeDoneEventDto(source: final source):
        _finish(source);
      case TranscribeFailedEventDto(error: final error):
        _stop(error ?? l10n.speechRecognitionFailed);
      case TranscribeStoppedEventDto():
        _stop(null);
    }
  }

  void _finish(SubtitleSource? source) {
    _stop(null);
    if (source != null) onDone(source);
  }

  void _stop(String? message) {
    running = false;
    error = message;
    _events?.cancel();
    notifyListeners();
  }

  /// "Recognizing speech… 34% · about 5 min left"
  String get label {
    if (step == 'download') {
      return l10n.speechDownloading;
    }
    final left = secondsLeft;
    final eta = left == null
        ? ''
        : left < 60
        ? l10n.speechAlmostDone
        : l10n.speechMinutesLeft((left / 60).round());
    return l10n.speechRecognizing((progress * 100).round(), eta);
  }

  void cancel() {
    if (running) {
      sidecar
          .send('POST', '/transcribe/$mediaId/cancel')
          .catchError((Object e) => <String, dynamic>{});
    }
    _stop(null);
  }

  @override
  void dispose() {
    _events?.cancel();
    super.dispose();
  }
}
