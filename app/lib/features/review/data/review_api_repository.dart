import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/review/domain/repositories/review_repository.dart';
import 'package:learnflex/features/vocabulary/data/vocabulary_dto.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';

/// [ReviewRepository] over the sidecar's HTTP API.
class ReviewApiRepository implements ReviewRepository {
  ReviewApiRepository(this._sidecar);

  final SidecarClient _sidecar;

  @override
  Future<Result<({int count, List<VocabEntry> entries})>> due({
    required int limit,
  }) => attempt(() async {
    final res = await _sidecar.send('GET', '/review/due?limit=$limit');
    return (
      count: res['due_count'] as int,
      entries: [
        for (final e in res['entries'] as List)
          VocabEntryDto.fromJson(e as Map<String, dynamic>).toDomain(),
      ],
    );
  });

  @override
  Future<Result<Map<String, int>>> preview(int entryId) => attempt(() async {
    final res = await _sidecar.send('GET', '/review/$entryId/preview');
    return {
      for (final MapEntry(:key, :value) in res.entries)
        if (value is int) key: value,
    };
  });

  @override
  Future<Result<Unit>> grade(int entryId, String rating) => attempt(() async {
    await _sidecar.send('POST', '/review/$entryId', {'rating': rating});
    return unit;
  });
}
