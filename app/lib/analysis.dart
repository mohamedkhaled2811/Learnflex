import 'dart:async';

import 'package:flutter/foundation.dart';

import 'core/sidecar/sidecar_client.dart';

/// One subtitle source's pre-watch analysis: cards as the sidecar saves them, its progress,
/// and the learner's word status. Starting it resumes an earlier run; a finished one just loads.
class Analysis extends ChangeNotifier {
  Analysis(this.sidecar, this.sourceId);

  final SidecarClient sidecar;
  final int sourceId;
  int? id;
  String status = 'starting'; // then running, done, failed or cancelled
  double progress = 0;
  String? error;

  /// Cards in time order (by first line), each with `lemma`, `term`, `type`, `first_cue_idx`,
  /// the card fields and `occurrences` [{cue_idx, start_ms}].
  final cards = <Map<String, dynamic>>[];
  final _ids = <int>{};

  /// Word status by lemma: 'known', 'learning' or 'unknown'. No entry: never answered.
  final statuses = <String, String>{};

  int _contentWords = 0;
  Map<String, int> _rare =
      {}; // rare lemma → occurrences, for the comprehension estimate
  StreamSubscription<Map<String, dynamic>>? _events;
  bool _closed = false;

  bool get finished => const {'done', 'failed', 'cancelled'}.contains(status);

  /// Cards the quiz hasn't asked about yet, in time order.
  Iterable<Map<String, dynamic>> get unanswered =>
      cards.where((c) => !statuses.containsKey(c['lemma']));

  bool isKnown(String lemma) => statuses[lemma] == 'known';

  /// Content words already known ÷ all content words (SPEC › Pre-watch screen). Words more common
  /// than the level's threshold count as known; rare ones only once the learner says so.
  double? get comprehension {
    if (_contentWords == 0) return null;
    var unknown = 0;
    _rare.forEach((lemma, n) {
      if (!isKnown(lemma)) unknown += n;
    });
    return 1 - unknown / _contentWords;
  }

  Future<void> start() async {
    status = 'starting';
    error = null;
    notifyListeners();
    try {
      final r = await sidecar.send('POST', '/analysis/start', {
        'source_id': sourceId,
      });
      if (_closed) return;
      id = r['analysis_id'] as int;
      if (r['status'] != 'done') {
        // Listen before loading, so no batch saved in between is missed; `_add` drops repeats.
        _events = sidecar
            .events('/analysis/$id/events')
            .listen(
              _onEvent,
              onError: (Object e) => _fail('$e'),
              cancelOnError: true,
            );
      }
      await _load();
    } catch (e) {
      _fail('$e');
    }
  }

  Future<void> _load() async {
    final all = await sidecar.send('GET', '/analysis/$id/cards');
    if (_closed) return;
    if (status == 'starting') status = all['status'] as String;
    if (status == 'running') {
      progress = (all['progress'] as num).toDouble();
    }
    _add((all['cards'] as List).cast<Map<String, dynamic>>());
    if (all['comprehension'] case final Map<String, dynamic> c) {
      _contentWords = c['total'] as int;
      _rare = (c['unknown'] as Map).cast<String, int>();
    }
    notifyListeners();
  }

  void _reload() =>
      _load().catchError((Object e) => debugPrint('analysis reload: $e'));

  void _add(List<Map<String, dynamic>> more) {
    for (final c in more) {
      if (!_ids.add(c['id'] as int)) continue;
      cards.add(c);
      if (c['status'] case final String s) statuses[c['lemma'] as String] = s;
    }
    cards.sort(
      (a, b) => (a['first_cue_idx'] as int) - (b['first_cue_idx'] as int),
    );
  }

  void _onEvent(Map<String, dynamic> e) {
    if (_closed) return;
    switch (e['type']) {
      case 'progress':
        status = 'running';
        progress = (e['progress'] as num).toDouble();
      case 'cards':
        _add((e['cards'] as List).cast<Map<String, dynamic>>());
        // The counts exist once the words step is saved.
        if (_contentWords == 0) _reload();
      case 'status':
        status = e['status'] as String;
        error = e['error'] as String?;
        if (status == 'done') progress = 1;
        _reload(); // catch anything saved while the event stream was connecting
    }
    notifyListeners();
  }

  void _fail(String message) {
    if (_closed) return;
    status = 'failed';
    error = message;
    notifyListeners();
  }

  /// Quiz answer, "I know this" and the like. Saved in the sidecar; shown at once.
  Future<void> setStatus(String lemma, String value) async {
    statuses[lemma] = value;
    notifyListeners();
    try {
      await sidecar.send('POST', '/words/status', {
        'lemma': lemma,
        'status': value,
      });
    } catch (e) {
      debugPrint('word status not saved: $e');
    }
  }

  /// The file was closed or another subtitle source picked: stop listening and stop the job.
  /// What's saved stays, and the next start resumes it.
  void close() {
    _closed = true;
    _events?.cancel();
    if (id != null && !finished) {
      sidecar
          .send('POST', '/analysis/$id/cancel')
          .catchError((Object e) => <String, dynamic>{});
    }
    dispose();
  }
}
