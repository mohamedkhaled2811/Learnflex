import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/vocabulary/domain/entities/film.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';
import 'package:learnflex/features/vocabulary/domain/repositories/vocabulary_repository.dart';
import 'package:learnflex/features/vocabulary/domain/vocabulary_filter.dart';

/// [VocabularyRepository] over the sidecar's HTTP API, turning a filter into the
/// query the endpoint takes.
///
/// [now] is the clock the "saved within N days" filter is measured against. It
/// is a dependency rather than a call to [DateTime.now] in the middle of the
/// query, so what the list asked for can be asserted.
class VocabularyApiRepository implements VocabularyRepository {
  VocabularyApiRepository(this._sidecar, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final SidecarClient _sidecar;
  final DateTime Function() _now;

  @override
  Future<Result<({List<VocabEntry> entries, int total})>> search(
    VocabularyFilter filter, {
    required int limit,
    required int offset,
  }) => attempt(() async {
    final since = filter.sinceDays == null
        ? null
        : _now().subtract(Duration(days: filter.sinceDays!));
    final uri = Uri(
      path: '/vocabulary',
      queryParameters: {
        if (filter.query.isNotEmpty) 'q': filter.query,
        'status': ?filter.status,
        'kind': ?filter.kind,
        'media_id': ?filter.mediaId,
        if (since != null) 'since': '${since.millisecondsSinceEpoch ~/ 1000}',
        'sort': filter.sort,
        'limit': '$limit',
        'offset': '$offset',
      },
    );
    final res = await _sidecar.send('GET', '$uri');
    return (
      entries: [
        for (final e in res['entries'] as List)
          VocabEntry.fromJson(e as Map<String, dynamic>),
      ],
      total: res['total'] as int,
    );
  });

  @override
  Future<Result<List<Film>>> films() => attempt(() async {
    final res = await _sidecar.send('GET', '/vocabulary/films');
    return [
      for (final m in res['films'] as List)
        (
          mediaId: m['media_id'] as String,
          title: m['title'] as String,
          count: m['count'] as int,
        ),
    ];
  });

  @override
  Future<Result<VocabEntry>> saveCard({
    required int sourceId,
    required int cueIndex,
    required Map<String, dynamic> card,
  }) => attempt(() async {
    final res = await _sidecar.send('POST', '/vocabulary', {
      'source_id': sourceId,
      'cue_index': cueIndex,
      'card': card,
    });
    return VocabEntry.fromJson(res);
  });

  @override
  Future<Result<Unit>> setStatus({
    required String lemma,
    required String status,
  }) => attempt(() async {
    await _sidecar.send('POST', '/words/status', {
      'lemma': lemma,
      'status': status,
    });
    return unit;
  });

  @override
  Future<Result<VocabEntry>> saveNotes(int id, String notes) =>
      attempt(() async {
        final res = await _sidecar.send('PATCH', '/vocabulary/$id', {
          'notes': notes,
        });
        return VocabEntry.fromJson(res);
      });

  @override
  Future<Result<Unit>> delete(int id) => attempt(() async {
    await _sidecar.send('DELETE', '/vocabulary/$id');
    return unit;
  });

  @override
  Future<Result<int>> export({
    required String format,
    required String path,
    String? mediaId,
  }) => attempt(() async {
    final res = await _sidecar.send('POST', '/vocabulary/export', {
      'format': format,
      'path': path,
      'media_id': mediaId,
    });
    return res['written'] as int;
  });
}
