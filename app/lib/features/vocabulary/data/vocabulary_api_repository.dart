import 'package:learnflex/core/error/failure_mapper.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/vocabulary/domain/entities/film.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';
import 'package:learnflex/features/vocabulary/domain/repositories/vocabulary_repository.dart';
import 'package:learnflex/features/vocabulary/domain/vocabulary_filter.dart';

/// [VocabularyRepository] over the sidecar's HTTP API, turning a filter into the
/// query the endpoint takes.
class VocabularyApiRepository implements VocabularyRepository {
  VocabularyApiRepository(this._sidecar);

  final SidecarClient _sidecar;

  @override
  Future<({List<VocabEntry> entries, int total})> search(
    VocabularyFilter filter, {
    required int limit,
    required int offset,
  }) => _mapped(() async {
    final since = filter.sinceDays == null
        ? null
        : DateTime.now().subtract(Duration(days: filter.sinceDays!));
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
  Future<List<Film>> films() => _mapped(() async {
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
  Future<VocabEntry> saveCard({
    required int sourceId,
    required int cueIndex,
    required Map<String, dynamic> card,
  }) => _mapped(() async {
    final res = await _sidecar.send('POST', '/vocabulary', {
      'source_id': sourceId,
      'cue_index': cueIndex,
      'card': card,
    });
    return VocabEntry.fromJson(res);
  });

  @override
  Future<void> setStatus({required String lemma, required String status}) =>
      _mapped(() async {
        await _sidecar.send('POST', '/words/status', {
          'lemma': lemma,
          'status': status,
        });
      });

  @override
  Future<VocabEntry> saveNotes(int id, String notes) => _mapped(() async {
    final res = await _sidecar.send('PATCH', '/vocabulary/$id', {
      'notes': notes,
    });
    return VocabEntry.fromJson(res);
  });

  @override
  Future<void> delete(int id) => _mapped(() async {
    await _sidecar.send('DELETE', '/vocabulary/$id');
  });

  @override
  Future<int> export({
    required String format,
    required String path,
    String? mediaId,
  }) => _mapped(() async {
    final res = await _sidecar.send('POST', '/vocabulary/export', {
      'format': format,
      'path': path,
      'media_id': mediaId,
    });
    return res['written'] as int;
  });

  /// Runs [request], mapping a transport error to its `Failure` and rethrowing
  /// anything else unchanged.
  Future<T> _mapped<T>(Future<T> Function() request) async {
    try {
      return await request();
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(toFailure(error) ?? error, stackTrace);
    }
  }
}
