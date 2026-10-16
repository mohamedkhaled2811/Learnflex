import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:learnflex/features/subtitles/data/subtitle_dto.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

import 'core/sidecar/sidecar_client.dart';
import 'core/strings/l10n.dart';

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
      final r = await sidecar.send('POST', '/transcribe', {
        'media_id': mediaId,
      });
      if (r['status'] == 'done') return _finish(r['source']);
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

  void _onEvent(Map<String, dynamic> e) {
    if (e['type'] == 'progress') {
      step = e['step'] as String;
      progress = (e['progress'] as num).toDouble();
      secondsLeft = e['seconds_left'] as int?;
      notifyListeners();
    } else if (e['type'] == 'status') {
      switch (e['status']) {
        case 'done':
          _finish(e['source']);
        case 'failed':
          _stop(e['error'] as String? ?? l10n.speechRecognitionFailed);
        default: // cancelled, or idle: nothing running for this file
          _stop(null);
      }
    }
  }

  void _finish(Object? source) {
    _stop(null);
    onDone(
      SubtitleSourceDto.fromJson(
        (source as Map).cast<String, dynamic>(),
      ).toDomain(),
    );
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
