import 'package:flutter/foundation.dart';

import 'core/sidecar/sidecar_client.dart';

const kinds = ['word', 'phrasal_verb', 'idiom', 'slang', 'expression'];

/// A saved word as `GET /vocabulary` returns it.
class VocabEntry {
  VocabEntry(Map<String, dynamic> j)
    : id = j['id'] as int,
      term = j['term'] as String,
      lemma = j['lemma'] as String,
      kind = j['kind'] as String,
      translation = j['translation'] as String,
      explanation = j['explanation'] as String,
      ipa = j['ipa'] as String?,
      sentence = j['sentence'] as String,
      notes = j['notes'] as String?,
      status = j['status'] as String,
      mediaTitle = j['media_title'] as String?,
      mediaPath = j['media_path'] as String?,
      fileExists = j['file_exists'] as bool,
      start = _ms(j['start_ms']),
      end = _ms(j['end_ms']),
      offset = _ms(j['offset_ms']) ?? Duration.zero,
      dueAt = j['due_at'] as int?,
      savedAt = DateTime.fromMillisecondsSinceEpoch(
        (j['created_at'] as int) * 1000,
      );

  static Duration? _ms(Object? v) =>
      v == null ? null : Duration(milliseconds: v as int);

  final int id;
  final String term, lemma, kind, translation, explanation, sentence;
  final String? ipa, notes, mediaTitle, mediaPath;
  final bool fileExists;
  final Duration? start, end;
  final Duration
  offset; // the film's subtitle sync, so the clip lines up like the player
  final int? dueAt;
  final DateTime savedAt;
  String status; // unknown | learning | known

  bool get canPlay =>
      fileExists && mediaPath != null && start != null && end != null;
}

typedef Film = ({String mediaId, String title, int count});

/// The vocabulary list: filters, the loaded pages, and the actions on an entry.
class VocabularyModel extends ChangeNotifier {
  VocabularyModel(this.sidecar);

  final SidecarClient sidecar;
  static const pageSize = 50;

  String query = '';
  String? status, kind, mediaId;
  int? sinceDays;
  String sort = 'newest';

  List<VocabEntry> entries = [];
  int total = 0;
  bool loading = false;
  String? error;
  List<Film> films = [];
  int dueCount = 0;
  int _request = 0; // only the newest list request may change the list

  Future<void> refresh() => _load(reset: true);

  Future<void> loadMore() async {
    if (!loading && entries.length < total) await _load(reset: false);
  }

  Future<void> _load({required bool reset}) async {
    final request = ++_request;
    loading = true;
    error = null;
    notifyListeners();
    final since = sinceDays == null
        ? null
        : DateTime.now().subtract(Duration(days: sinceDays!));
    final uri = Uri(
      path: '/vocabulary',
      queryParameters: {
        if (query.isNotEmpty) 'q': query,
        'status': ?status,
        'kind': ?kind,
        'media_id': ?mediaId,
        if (since != null) 'since': '${since.millisecondsSinceEpoch ~/ 1000}',
        'sort': sort,
        'limit': '$pageSize',
        'offset': '${reset ? 0 : entries.length}',
      },
    );
    try {
      final res = await sidecar.send('GET', '$uri');
      if (request != _request) return;
      final page = [
        for (final e in res['entries'] as List)
          VocabEntry(e as Map<String, dynamic>),
      ];
      entries = reset ? page : [...entries, ...page];
      total = res['total'] as int;
    } catch (e) {
      if (request == _request) error = '$e';
    } finally {
      if (request == _request) {
        loading = false;
        notifyListeners();
      }
    }
  }

  /// The film filter's choices and the review count; both change as words are saved.
  Future<void> loadSummary() async {
    try {
      final f = await sidecar.send('GET', '/vocabulary/films');
      final due = await sidecar.send('GET', '/review/due?limit=1');
      films = [
        for (final m in f['films'] as List)
          (
            mediaId: m['media_id'] as String,
            title: m['title'] as String,
            count: m['count'] as int,
          ),
      ];
      dueCount = due['due_count'] as int;
      notifyListeners();
    } catch (e) {
      debugPrint('vocabulary summary: $e');
    }
  }

  Future<void> setStatus(VocabEntry e, String value) async {
    final before = e.status;
    e.status = value;
    notifyListeners();
    try {
      await sidecar.send('POST', '/words/status', {
        'lemma': e.lemma,
        'status': value,
      });
    } catch (err) {
      e.status = before;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> saveNotes(VocabEntry e, String notes) async {
    final saved = VocabEntry(
      await sidecar.send('PATCH', '/vocabulary/${e.id}', {'notes': notes}),
    );
    entries = [for (final x in entries) x.id == e.id ? saved : x];
    notifyListeners();
  }

  /// Hides the entry at once; [deleteForGood] removes it once the undo chance is gone.
  int hide(VocabEntry e) {
    final at = entries.indexOf(e);
    entries = [...entries]..removeAt(at);
    total--;
    notifyListeners();
    return at;
  }

  void unhide(VocabEntry e, int at) {
    entries = [...entries]..insert(at.clamp(0, entries.length), e);
    total++;
    notifyListeners();
  }

  Future<void> deleteForGood(VocabEntry e) async {
    await sidecar.send('DELETE', '/vocabulary/${e.id}');
    await loadSummary();
  }

  /// Writes a CSV file or a folder of Obsidian notes; returns how many words went in.
  Future<int> export(String format, String path, {String? mediaId}) async {
    final res = await sidecar.send('POST', '/vocabulary/export', {
      'format': format,
      'path': path,
      'media_id': mediaId,
    });
    return res['written'] as int;
  }
}
