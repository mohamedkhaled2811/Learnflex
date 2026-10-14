import 'package:learnflex/core/error/failure_mapper.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/review/domain/repositories/review_repository.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';

/// [ReviewRepository] over the sidecar's HTTP API.
class ReviewApiRepository implements ReviewRepository {
  ReviewApiRepository(this._sidecar);

  final SidecarClient _sidecar;

  @override
  Future<({int count, List<VocabEntry> entries})> due({required int limit}) =>
      _mapped(() async {
        final res = await _sidecar.send('GET', '/review/due?limit=$limit');
        return (
          count: res['due_count'] as int,
          entries: [
            for (final e in res['entries'] as List)
              VocabEntry.fromJson(e as Map<String, dynamic>),
          ],
        );
      });

  @override
  Future<Map<String, int>> preview(int entryId) => _mapped(() async {
    final res = await _sidecar.send('GET', '/review/$entryId/preview');
    return {
      for (final MapEntry(:key, :value) in res.entries)
        if (value is int) key: value,
    };
  });

  @override
  Future<void> grade(int entryId, String rating) => _mapped(() async {
    await _sidecar.send('POST', '/review/$entryId', {'rating': rating});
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
